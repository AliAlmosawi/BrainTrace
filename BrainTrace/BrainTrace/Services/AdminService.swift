//
//  AdminService.swift
//  BrainTrace
//
//  Feature 15 · Admin Management (Mujtaba).
//  Figma 21 · "Admin management – reports, subjects and users".
//  Three jobs for admins, all stored in Firestore so every phone sees the same thing:
//    • Reports  – numbers from the review queue (Feature 14): waiting, approved, rejected, top reasons.
//    • Subjects – open or close a subject for new quiz rooms: appConfig/subjects = { closed: [String] }.
//    • Players  – list players (from handles/) and suspend or reinstate them:
//                 suspensions/{uid} = { handle, reason, note, by, createdAt, appeal, appealedAt }.
//  A suspended player sees a "suspended" screen instead of the app until an admin reinstates them.
//

import Foundation
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// MARK: - Models

/// Numbers for the Reports card.
struct AdminStats {
    var openReports = 0
    var openQuizzes = 0
    var approved = 0
    var rejected = 0
    /// Report reasons, most common first.
    var topReasons: [(reason: ReportReason, count: Int)] = []

    var waiting: Int { openReports + openQuizzes }
}

/// Why an admin suspends a player.
enum SuspensionReason: String, CaseIterable, Identifiable {
    case cheating, offensive, spam, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .cheating:  "Cheating in matches"
        case .offensive: "Offensive name or content"
        case .spam:      "Spam reports or quizzes"
        case .other:     "Something else"
        }
    }
}

struct Suspension {
    let reason: SuspensionReason
    let note: String
    let createdAt: Date
    /// The player's message to the admins, if they think it's a mistake (one per suspension).
    let appeal: String?

    /// Keep in step with firestore.rules.
    static let appealLimit = 300

    init(data: [String: Any]) {
        reason = SuspensionReason(rawValue: data["reason"] as? String ?? "") ?? .other
        note = data["note"] as? String ?? ""
        appeal = (data["appeal"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
    }
}

/// A player as the admin sees them.
struct PlayerAccount: Identifiable {
    let id: String              // Firebase uid
    let handle: String
    var suspension: Suspension?

    var isSuspended: Bool { suspension != nil }
}

enum AdminError: LocalizedError {
    case notSignedIn, ownAccount, refused
    case other(String)

    var errorDescription: String? {
        switch self {
        case .notSignedIn: "Log in to use admin tools."
        case .ownAccount: "You can't suspend your own account."
        case .refused: "This account can't be suspended. Admins can't suspend other admins."
        case .other(let message): message
        }
    }

    init(_ error: Error) {
        if let adminError = error as? AdminError {
            self = adminError
            return
        }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain,
           FirestoreErrorCode.Code(rawValue: nsError.code) == .permissionDenied {
            self = .other("Admin tools aren't switched on yet. Add the \"appConfig\" and \"suspensions\" rules in the Firebase console.")
        } else if nsError.domain == FirestoreErrorDomain,
                  [.unavailable, .deadlineExceeded].contains(FirestoreErrorCode.Code(rawValue: nsError.code)) {
            self = .other("Can't reach the server. Check your internet connection and try again.")
        } else {
            self = .other(error.localizedDescription)
        }
    }
}

// MARK: - Admin actions

enum AdminService {
    private static var db: Firestore { Firestore.firestore() }
    private static var subjectsDoc: DocumentReference { db.collection("appConfig").document("subjects") }
    private static var suspensions: CollectionReference { db.collection("suspensions") }

    private static func currentUserID() throws -> String {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else {
            throw AdminError.notSignedIn
        }
        return uid
    }

    /// Counts everything in the review queue.
    static func stats() async throws -> AdminStats {
        _ = try currentUserID()
        do {
            let snapshot = try await db.collection("reviewQueue").getDocuments()
            var stats = AdminStats()
            var reasons: [ReportReason: Int] = [:]
            var openQuestions: Set<String> = []     // reports of one question count once, like in the queue
            for document in snapshot.documents {
                guard let item = ReviewItem(id: document.documentID, data: document.data()) else { continue }
                switch (item.status, item.kind) {
                case (.open, .report): openQuestions.insert(item.groupID)
                case (.open, .quiz): stats.openQuizzes += 1
                case (.approved, _): stats.approved += 1
                case (.rejected, _): stats.rejected += 1
                }
                if item.kind == .report, let reason = item.reason {
                    reasons[reason, default: 0] += 1
                }
            }
            stats.openReports = openQuestions.count
            stats.topReasons = reasons
                .sorted { $0.value == $1.value ? $0.key.rawValue < $1.key.rawValue : $0.value > $1.value }
                .map { ($0.key, $0.value) }
            return stats
        } catch {
            throw AdminError(error)
        }
    }

    /// Opens or closes a subject for new quiz rooms.
    static func setSubject(_ subject: QuizSubject, open: Bool) async throws {
        let uid = try currentUserID()
        do {
            try await subjectsDoc.setData([
                "closed": open ? FieldValue.arrayRemove([subject.rawValue])
                               : FieldValue.arrayUnion([subject.rawValue]),
                "updatedBy": uid,
                "updatedAt": FieldValue.serverTimestamp()
            ], merge: true)
        } catch {
            throw AdminError(error)
        }
    }

    /// Every player who has picked a handle, with their suspension if they have one.
    static func players() async throws -> [PlayerAccount] {
        _ = try currentUserID()
        do {
            async let handleDocs = db.collection("handles").getDocuments()
            async let suspensionDocs = suspensions.getDocuments()
            let (handles, suspended) = try await (handleDocs, suspensionDocs)

            var byID: [String: Suspension] = [:]
            for document in suspended.documents {
                byID[document.documentID] = Suspension(data: document.data())
            }
            // One row per player, even if an old handle was left behind.
            var seen = Set<String>()
            return handles.documents.compactMap { document -> PlayerAccount? in
                let data = document.data()
                guard let uid = data["uid"] as? String, seen.insert(uid).inserted else { return nil }
                let handle = data["handle"] as? String ?? "@" + document.documentID
                return PlayerAccount(id: uid, handle: handle, suspension: byID[uid])
            }
            .sorted { $0.handle.localizedCaseInsensitiveCompare($1.handle) == .orderedAscending }
        } catch {
            throw AdminError(error)
        }
    }

    static func suspend(_ player: PlayerAccount, reason: SuspensionReason, note: String) async throws {
        let uid = try currentUserID()
        guard player.id != uid else { throw AdminError.ownAccount }
        do {
            try await suspensions.document(player.id).setData([
                "handle": player.handle,
                "reason": reason.rawValue,
                "note": note.trimmingCharacters(in: .whitespacesAndNewlines),
                "by": uid,
                "createdAt": FieldValue.serverTimestamp()
            ])
        } catch {
            // This admin can already read the player list, so a refusal here is about this
            // account: the rules don't let one admin suspend another.
            let nsError = error as NSError
            if nsError.domain == FirestoreErrorDomain,
               FirestoreErrorCode.Code(rawValue: nsError.code) == .permissionDenied {
                throw AdminError.refused
            }
            throw AdminError(error)
        }
        // Suspended players leave the rankings (Feature 11). Their points are kept, and the
        // row comes back once they're reinstated and open Rankings or finish a match.
        try? await db.collection("leaderboard").document(player.id).delete()
    }

    /// A suspended player's own message to the admins. It's kept with the suspension,
    /// so reinstating the player removes it too.
    static func appeal(_ message: String) async throws {
        let uid = try currentUserID()
        try await suspensions.document(uid).updateData([
            "appeal": message,
            "appealedAt": FieldValue.serverTimestamp()
        ])
    }

    static func reinstate(_ player: PlayerAccount) async throws {
        _ = try currentUserID()
        do {
            try await suspensions.document(player.id).delete()
        } catch {
            throw AdminError(error)
        }
    }
}

// MARK: - Live settings every player follows

/// Which subjects are open for new rooms. Kept live so an admin's change reaches every phone.
@Observable
final class SubjectSettings {
    static let shared = SubjectSettings()

    private(set) var closed: Set<QuizSubject> = []
    /// Set when the settings couldn't be read (rule missing or offline). Admin screens show it.
    private(set) var loadError: String?
    @ObservationIgnored private var listener: ListenerRegistration?

    func isOpen(_ subject: QuizSubject) -> Bool { !closed.contains(subject) }

    func startListening() {
        guard listener == nil, FirebaseApp.app() != nil else { return }
        listener = Firestore.firestore().collection("appConfig").document("subjects")
            .addSnapshotListener { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if let error {
                        // Players carry on with every subject open; admins see why.
                        self.loadError = AdminError(error).localizedDescription
                        self.listener?.remove()
                        self.listener = nil      // so opening the page again retries
                        return
                    }
                    self.loadError = nil
                    let names = snapshot?.data()?["closed"] as? [String] ?? []
                    self.closed = Set(names.compactMap { QuizSubject(rawValue: $0) })
                }
            }
    }
}

/// Watches whether the signed-in player is suspended.
@Observable
final class SuspensionWatcher {
    private(set) var suspension: Suspension?
    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var watchedID: String?

    func watch(_ uid: String?) {
        guard uid != watchedID else { return }
        listener?.remove()
        listener = nil
        suspension = nil
        watchedID = uid
        guard let uid, FirebaseApp.app() != nil else { return }
        listener = Firestore.firestore().collection("suspensions").document(uid)
            .addSnapshotListener { [weak self] snapshot, _ in
                MainActor.assumeIsolated {
                    // Missing rule or offline: never lock a player out by mistake.
                    if let snapshot, snapshot.exists, let data = snapshot.data() {
                        self?.suspension = Suspension(data: data)
                    } else {
                        self?.suspension = nil
                    }
                }
            }
    }
}
