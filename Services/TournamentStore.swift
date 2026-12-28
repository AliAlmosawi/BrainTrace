//
//  TournamentStore.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//  Integration: uses @Observable (like AuthService) instead of
//  Combine's ObservableObject, so views read it with @Environment.
//
//  Online (26 Dec): tournaments and every player's joins/answers are shared through
//  Firestore, so all phones see the same tournaments, headcounts, lobbies and results.
//    tournaments/{id}        = { json: <Tournament>, updatedAt }   (admins create / edit / cancel)
//    tournamentPlayers/{uid} = { json: <PlayerEntry>, updatedAt }  (each player writes only their own)
//  The last state is also kept on the phone, so the screen still works offline or
//  before the Firestore rules are added.
//

import SwiftUI
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

enum TournamentError: LocalizedError {
    case closed, full, locked
    case capacityTooLow(Int)
    case invalidQuestion(String)

    var errorDescription: String? {
        switch self {
        case .closed: "This tournament isn't open for joining."
        case .full: "This tournament is full."
        case .locked: "Questions can't be changed once the tournament has started."
        case .capacityTooLow(let joined):
            joined > 0 ? "\(joined) learners have already joined, so places can't go below that."
                       : "There must be at least 1 place."
        case .invalidQuestion(let reason): reason
        }
    }
}

@Observable
final class TournamentStore {
    private(set) var tournaments: [Tournament] = []

    /// Integration: each signed-in account's own joins, answers and seen notices,
    /// keyed by Firebase uid, so accounts on the same phone don't share them.
    private(set) var players: [String: PlayerEntry] = [:]
    private(set) var currentUserID: String?
    @ObservationIgnored private var currentUserName = "Player"

    /// Set when tournaments can't be shared online (offline or Firestore rule missing).
    private(set) var syncError: String?
    @ObservationIgnored private var tournamentListener: ListenerRegistration?
    @ObservationIgnored private var playerListener: ListenerRegistration?

    struct PlayerEntry: Codable {
        var name: String
        var joinedIDs: Set<UUID> = []
        var attempts: [UUID: Attempt] = [:]
        var seenCancellations: Set<UUID> = []
    }

    // v3: starts empty. Older versions were seeded with sample tournaments.
    @ObservationIgnored private let storageKey = "braintrace.tournaments.v3"

    /// No sample data: tournaments only exist once an admin creates them.
    init() {
        load()
    }

    /// Called whenever the Firebase account or the player's name changes.
    func setCurrentUser(id: String?, name: String) {
        currentUserID = id
        currentUserName = name
        if id != nil { startListening() }
        if let id, players[id] != nil, players[id]?.name != name {
            players[id]?.name = name
            saveMe()
        }
    }

    private var me: PlayerEntry? { currentUserID.flatMap { players[$0] } }

    // MARK: Lookups

    var joinedIDs: Set<UUID> { me?.joinedIDs ?? [] }

    func tournament(_ id: UUID) -> Tournament? { tournaments.first { $0.id == id } }
    func isJoined(_ tournament: Tournament) -> Bool { joinedIDs.contains(tournament.id) }
    func attempt(for id: UUID) -> Attempt { me?.attempts[id] ?? Attempt() }

    func canEditQuestions(_ tournament: Tournament) -> Bool {
        tournament.currentPhase == .upcoming || tournament.currentPhase == .lobbyOpen
    }

    /// Names of the other accounts that joined (for the lobby).
    func otherPlayers(in tournament: Tournament) -> [String] {
        players.filter { $0.key != currentUserID && $0.value.joinedIDs.contains(tournament.id) }
            .map(\.value.name)
            .sorted()
    }

    private func index(of id: UUID) -> Int? { tournaments.firstIndex { $0.id == id } }

    /// Changes the current account's entry (creating it on first use).
    private func updateMe(_ change: (inout PlayerEntry) -> Void) {
        guard let id = currentUserID else { return }
        var entry = players[id] ?? PlayerEntry(name: currentUserName)
        entry.name = currentUserName
        change(&entry)
        players[id] = entry
    }

    /// Real headcount: the accounts that joined.
    private func refreshCount(_ i: Int) {
        let id = tournaments[i].id
        tournaments[i].participantCount = players.values.filter { $0.joinedIDs.contains(id) }.count
    }

    private func refreshAllCounts() {
        for i in tournaments.indices { refreshCount(i) }
    }

    // MARK: Player actions

    func join(_ tournament: Tournament) throws {
        guard currentUserID != nil, let i = index(of: tournament.id), !isJoined(tournament) else { return }
        let phase = tournaments[i].currentPhase
        guard phase == .upcoming || phase == .lobbyOpen else { throw TournamentError.closed }
        guard !tournaments[i].isFull else { throw TournamentError.full }

        updateMe { $0.joinedIDs.insert(tournament.id) }
        refreshCount(i)
        saveMe()
    }

    func leave(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), isJoined(tournament) else { return }
        updateMe {
            $0.joinedIDs.remove(tournament.id)
            $0.attempts[tournament.id] = nil
        }
        refreshCount(i)
        saveMe()
    }

    func submit(choice: Int, for question: TournamentQuestion, in tournamentID: UUID) {
        updateMe { $0.attempts[tournamentID, default: Attempt()].answers[question.id] = choice }
        saveMe()
    }

    /// When this question was first shown to you; saved the first time it is asked for.
    func questionStart(for questionID: UUID, in tournamentID: UUID) -> Date {
        if let started = attempt(for: tournamentID).questionStartedAt?[questionID] { return started }
        let now = Date()
        updateMe { entry in
            var attempt = entry.attempts[tournamentID] ?? Attempt()
            attempt.questionStartedAt = (attempt.questionStartedAt ?? [:]).merging([questionID: now]) { old, _ in old }
            entry.attempts[tournamentID] = attempt
        }
        saveMe()
        return now
    }

    /// Moves to the next question. Returns true when this call finished the tournament.
    @discardableResult
    func advance(in tournamentID: UUID) -> Bool {
        guard let t = tournament(tournamentID) else { return false }
        var finishedNow = false
        updateMe { entry in
            var attempt = entry.attempts[tournamentID] ?? Attempt()
            attempt.currentIndex += 1
            if attempt.currentIndex >= t.questions.count && !attempt.isFinished {
                attempt.isFinished = true
                finishedNow = true
            }
            entry.attempts[tournamentID] = attempt
        }
        saveMe()
        return finishedNow
    }

    // MARK: Admin actions

    func add(_ tournament: Tournament) {
        tournaments.append(tournament)
        save(tournament.id)
    }

    /// Cancelling keeps the record. Every account that joined sees a notice (see `notices`).
    func cancel(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), !tournaments[i].isCancelled else { return }
        tournaments[i].isCancelled = true
        save(tournament.id)
    }

    func setCapacity(_ value: Int, for tournament: Tournament) throws {
        guard let i = index(of: tournament.id) else { return }
        let joined = tournaments[i].participantCount
        guard value >= max(1, joined) else { throw TournamentError.capacityTooLow(joined) }
        tournaments[i].capacity = value
        save(tournament.id)
    }

    /// Admin: changes the details of a tournament that hasn't started yet (Feature 13).
    func updateDetails(of tournament: Tournament, title: String, summary: String,
                       startsAt: Date, durationMinutes: Int, minLevel: Int, maxLevel: Int) throws {
        guard let i = index(of: tournament.id) else { return }
        let phase = tournaments[i].currentPhase
        guard phase == .upcoming || phase == .lobbyOpen else { throw TournamentError.locked }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { throw TournamentError.invalidQuestion("Give the tournament a title.") }
        guard startsAt > Date() else { throw TournamentError.invalidQuestion("Pick a start time in the future.") }
        tournaments[i].title = cleanTitle
        tournaments[i].summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        tournaments[i].startsAt = startsAt
        tournaments[i].durationMinutes = max(5, durationMinutes)
        tournaments[i].minLevel = min(minLevel, maxLevel)
        tournaments[i].maxLevel = max(minLevel, maxLevel)
        save(tournament.id)
    }

    func reschedule(_ tournament: Tournament, to date: Date) {
        guard let i = index(of: tournament.id) else { return }
        tournaments[i].startsAt = date
        save(tournament.id)
    }

    // MARK: Questions (admin)

    /// Adds the question, or updates it if one with the same id already exists.
    func saveQuestion(_ question: TournamentQuestion, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }

        var q = question
        q.text = q.text.trimmingCharacters(in: .whitespacesAndNewlines)
        q.options = q.options.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

        guard !q.text.isEmpty else {
            throw TournamentError.invalidQuestion("Write the question first.")
        }
        guard q.options.count >= 2, !q.options.contains(where: \.isEmpty) else {
            throw TournamentError.invalidQuestion("Add at least two answer options.")
        }
        guard q.options.indices.contains(q.correctIndex) else {
            throw TournamentError.invalidQuestion("Mark which answer is correct.")
        }

        if let j = tournaments[i].questions.firstIndex(where: { $0.id == q.id }) {
            tournaments[i].questions[j] = q
        } else {
            tournaments[i].questions.append(q)
        }
        save(tournamentID)
    }

    func deleteQuestions(at offsets: IndexSet, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }
        tournaments[i].questions.remove(atOffsets: offsets)
        save(tournamentID)
    }

    func moveQuestions(from source: IndexSet, to destination: Int, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }
        tournaments[i].questions.move(fromOffsets: source, toOffset: destination)
        save(tournamentID)
    }

    // MARK: Notices

    /// Only real events: a tournament *you* joined that an organizer cancelled, not yet acknowledged.
    var notices: [TournamentNotice] {
        guard let me else { return [] }
        return tournaments
            .filter { $0.isCancelled && me.joinedIDs.contains($0.id) && !me.seenCancellations.contains($0.id) }
            .map { TournamentNotice(id: $0.id, tournamentTitle: $0.title,
                                    message: "The organizer cancelled this tournament, so your place has been released.") }
    }

    func markSeen(_ notice: TournamentNotice) {
        guard me?.seenCancellations.contains(notice.id) == false else { return }
        updateMe { $0.seenCancellations.insert(notice.id) }
        saveMe()
    }

    // MARK: Results

    /// Real results: every account that finished this tournament. No simulated learners.
    func results(for tournament: Tournament) -> TournamentResults {
        let learners = players.compactMap { id, entry -> (name: String, attempt: Attempt, isYou: Bool)? in
            guard let attempt = entry.attempts[tournament.id], attempt.isFinished else { return nil }
            let isYou = id == currentUserID
            return (isYou ? "You" : entry.name, attempt, isYou)
        }
        return TournamentResults.build(for: tournament, learners: learners)
    }

    // MARK: Saving (Firestore + a copy on the phone)

    private struct Snapshot: Codable {
        var tournaments: [Tournament]
        var players: [String: PlayerEntry]
    }

    private var db: Firestore? { FirebaseApp.app() != nil ? Firestore.firestore() : nil }

    /// Saves one tournament online (admin changes) and the phone copy.
    private func save(_ tournamentID: UUID) {
        saveLocal()
        guard let db, let tournament = tournament(tournamentID), let json = Self.json(tournament) else { return }
        db.collection("tournaments").document(tournamentID.uuidString)
            .setData(["json": json, "updatedAt": FieldValue.serverTimestamp()]) { [weak self] error in
                MainActor.assumeIsolated { self?.report(error) }
            }
    }

    /// Saves the signed-in player's joins and answers online and the phone copy.
    private func saveMe() {
        saveLocal()
        guard let db, let id = currentUserID, id == Auth.auth().currentUser?.uid,
              let entry = players[id], let json = Self.json(entry) else { return }
        db.collection("tournamentPlayers").document(id)
            .setData(["json": json, "updatedAt": FieldValue.serverTimestamp()]) { [weak self] error in
                MainActor.assumeIsolated { self?.report(error) }
            }
    }

    private func saveLocal() {
        let snapshot = Snapshot(tournaments: tournaments, players: players)
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() {
        // Remove the old sample data (v2) so it never shows up again.
        UserDefaults.standard.removeObject(forKey: "braintrace.tournaments.v2")

        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        tournaments = snapshot.tournaments
        players = snapshot.players
    }

    // MARK: Following Firestore

    /// Follows every tournament and every player's progress. Called once someone is signed in.
    private func startListening() {
        guard tournamentListener == nil, let db, Auth.auth().currentUser != nil else { return }

        tournamentListener = db.collection("tournaments").addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard error == nil, let snapshot else { self.listenFailed(error); return }
                let remote = snapshot.documents.compactMap { document in
                    (document.data()["json"] as? String).flatMap { Self.decode(Tournament.self, from: $0) }
                }
                self.uploadLocalOnce(remote: remote)
                let remoteIDs = Set(remote.map(\.id))
                // Keep tournaments created on this phone that are still on their way up.
                self.tournaments = remote + self.tournaments.filter { !remoteIDs.contains($0.id) && self.pendingUpload.contains($0.id) }
                self.refreshAllCounts()
                self.syncError = nil
                self.saveLocal()
            }
        }

        playerListener = db.collection("tournamentPlayers").addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard error == nil, let snapshot else { self.listenFailed(error); return }
                var remote: [String: PlayerEntry] = [:]
                for document in snapshot.documents {
                    if let json = document.data()["json"] as? String,
                       let entry = Self.decode(PlayerEntry.self, from: json) {
                        remote[document.documentID] = entry
                    }
                }
                // Your own entry: if Firestore has none yet, send the one saved on this phone.
                if let id = self.currentUserID, remote[id] == nil, let mine = self.players[id] {
                    remote[id] = mine
                    self.players = remote
                    self.saveMe()
                } else {
                    self.players = remote
                }
                self.refreshAllCounts()
                self.saveLocal()
            }
        }
    }

    /// Tournaments made on this phone before they were shared online.
    @ObservationIgnored private var pendingUpload: Set<UUID> = []
    @ObservationIgnored private let uploadedKey = "braintrace.tournaments.uploaded"

    /// The first time this phone connects, tournaments that only existed here are sent online.
    private func uploadLocalOnce(remote: [Tournament]) {
        guard !UserDefaults.standard.bool(forKey: uploadedKey) else { return }
        UserDefaults.standard.set(true, forKey: uploadedKey)
        let remoteIDs = Set(remote.map(\.id))
        for tournament in tournaments where !remoteIDs.contains(tournament.id) {
            pendingUpload.insert(tournament.id)
            save(tournament.id)
        }
    }

    private func listenFailed(_ error: Error?) {
        tournamentListener?.remove(); tournamentListener = nil
        playerListener?.remove(); playerListener = nil
        report(error)
    }

    private func report(_ error: Error?) {
        guard let error else { return }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain,
           FirestoreErrorCode.Code(rawValue: nsError.code) == .permissionDenied {
            syncError = "Tournaments aren't shared online yet. Add the \"tournaments\" rules in the Firebase console."
        } else {
            syncError = "Offline: showing tournaments saved on this phone."
        }
    }

    /// Try again (e.g. when the Tournaments screen opens).
    func retrySync() {
        if tournamentListener == nil, currentUserID != nil { startListening() }
    }

    private static func json<T: Encodable>(_ value: T) -> String? {
        (try? JSONEncoder().encode(value)).flatMap { String(data: $0, encoding: .utf8) }
    }

    private static func decode<T: Decodable>(_ type: T.Type, from json: String) -> T? {
        json.data(using: .utf8).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}
