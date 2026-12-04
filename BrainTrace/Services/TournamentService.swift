//
//  TournamentService.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//

import Foundation
import Combine
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

enum TournamentError: LocalizedError {
    case notSignedIn, notAdmin, closed, full

    var errorDescription: String? {
        switch self {
        case .notSignedIn: "Please sign in first."
        case .notAdmin: "Only admins can do that."
        case .closed: "This tournament isn't open for joining."
        case .full: "This tournament is full."
        }
    }
}

@MainActor
final class TournamentService: ObservableObject {
    @Published private(set) var tournaments: [Tournament] = []
    @Published private(set) var joinedIDs: Set<String> = []
    @Published private(set) var isAdmin = false
    @Published private(set) var isLoading = true
    @Published var errorMessage: String?

    private lazy var db = Firestore.firestore()
    private var listeners: [ListenerRegistration] = []

    private var uid: String? { Auth.auth().currentUser?.uid }

    func isJoined(_ tournament: Tournament) -> Bool {
        tournament.id.map { joinedIDs.contains($0) } ?? false
    }

    // MARK: Listening

    func start() {
        // Keeps Xcode previews from crashing when Firebase isn't configured.
        guard FirebaseApp.app() != nil else { isLoading = false; return }
        guard listeners.isEmpty else { return }

        listeners.append(
            db.collection("tournaments").addSnapshotListener { [weak self] snapshot, error in
                let items = snapshot?.documents.compactMap { doc -> Tournament? in
                    do { return try doc.data(as: Tournament.self) }
                    catch { print("Could not decode tournament \(doc.documentID):", error); return nil }
                }
                let message = error?.localizedDescription
                Task { @MainActor in
                    if let items { self?.tournaments = items.sorted { $0.startsAt < $1.startsAt } }
                    self?.errorMessage = message
                    self?.isLoading = false
                }
            }
        )

        guard let uid else { return }

        listeners.append(
            db.collection("users").document(uid).collection("joinedTournaments")
                .addSnapshotListener { [weak self] snapshot, _ in
                    let ids = Set(snapshot?.documents.map(\.documentID) ?? [])
                    Task { @MainActor in self?.joinedIDs = ids }
                }
        )

        Task { await loadRole(uid: uid) }
    }

    func stop() {
        listeners.forEach { $0.remove() }
        listeners.removeAll()
        tournaments = []
        joinedIDs = []
        isAdmin = false
        isLoading = true
    }

    private func loadRole(uid: String) async {
        let doc = try? await db.collection("users").document(uid).getDocument()
        isAdmin = (doc?.data()?["role"] as? String) == "admin"
    }

    // MARK: Player actions

    func join(_ tournament: Tournament) async {
        guard let uid, let id = tournament.id else {
            errorMessage = TournamentError.notSignedIn.localizedDescription
            return
        }
        let tournamentRef = db.collection("tournaments").document(id)
        let participantRef = tournamentRef.collection("participants").document(uid)
        let joinedRef = db.collection("users").document(uid).collection("joinedTournaments").document(id)
        let name = Auth.auth().currentUser?.displayName ?? "Player"

        do {
            // A transaction stops two people from taking the last place at once.
            _ = try await db.runTransaction { transaction, errorPointer in
                do {
                    let tournamentSnap = try transaction.getDocument(tournamentRef)
                    let participantSnap = try transaction.getDocument(participantRef)
                    if participantSnap.exists { return nil }   // already joined

                    let data = tournamentSnap.data() ?? [:]
                    let count = data["participantCount"] as? Int ?? 0
                    let capacity = data["capacity"] as? Int ?? 0

                    guard data["status"] as? String == TournamentStatus.published.rawValue else {
                        throw TournamentError.closed
                    }
                    guard count < capacity else { throw TournamentError.full }

                    transaction.setData(["displayName": name, "joinedAt": FieldValue.serverTimestamp()],
                                        forDocument: participantRef)
                    transaction.setData(["joinedAt": FieldValue.serverTimestamp()], forDocument: joinedRef)
                    transaction.updateData(["participantCount": count + 1], forDocument: tournamentRef)
                    return nil
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func leave(_ tournament: Tournament) async {
        guard let uid, let id = tournament.id, joinedIDs.contains(id) else { return }
        let tournamentRef = db.collection("tournaments").document(id)

        let batch = db.batch()
        batch.deleteDocument(tournamentRef.collection("participants").document(uid))
        batch.deleteDocument(db.collection("users").document(uid).collection("joinedTournaments").document(id))
        batch.updateData(["participantCount": FieldValue.increment(Int64(-1))], forDocument: tournamentRef)

        do { try await batch.commit() } catch { errorMessage = error.localizedDescription }
    }

    // MARK: Admin actions (the real enforcement comes from security rules later)

    func create(_ tournament: Tournament) async throws {
        guard let uid else { throw TournamentError.notSignedIn }
        guard isAdmin else { throw TournamentError.notAdmin }

        var new = tournament
        new.createdBy = uid
        if new.inviteCode.isEmpty {
            new.inviteCode = String((0..<6).map { _ in "ABCDEFGHJKLMNPQRSTUVWXYZ".randomElement()! })
        }
        _ = try db.collection("tournaments").addDocument(from: new)
    }

    func cancel(_ tournament: Tournament) async throws {
        guard isAdmin else { throw TournamentError.notAdmin }
        guard let id = tournament.id else { return }
        try await db.collection("tournaments").document(id)
            .updateData(["status": TournamentStatus.cancelled.rawValue])
    }

    // MARK: Debug helper so you see data before the admin screens exist

    #if DEBUG
    func seedSampleTournaments() {
        guard let uid else { errorMessage = TournamentError.notSignedIn.localizedDescription; return }

        func sample(_ title: String, _ summary: String, _ sdg: String, _ topic: String,
                    hours: Double, joined: Int) -> [String: Any] {
            [
                "title": title, "summary": summary, "sdg": sdg, "topic": topic,
                "subject": "Logic", "minLevel": 2, "maxLevel": 4,
                "questionCount": 20, "secondsPerQuestion": 30,
                "capacity": 200, "participantCount": joined,
                "startsAt": Timestamp(date: Date().addingTimeInterval(hours * 3600)),
                "durationMinutes": 20, "status": "published",
                "inviteCode": "DEMO01", "createdBy": uid
            ]
        }

        let samples = [
            sample("Build a better tomorrow",
                   "Reason through clean energy, resilient systems and responsible innovation.",
                   "SDG 9", "Industry and innovation", hours: 2, joined: 128),
            sample("Learning without limits", "Questions on access to quality education.",
                   "SDG 4", "Education access", hours: 26, joined: 84),
            sample("A fairer starting line", "Explore what equal opportunity really takes.",
                   "SDG 10", "Reduced inequalities", hours: 72, joined: 56)
        ]
        samples.forEach { db.collection("tournaments").addDocument(data: $0) }
    }
    #endif
}
