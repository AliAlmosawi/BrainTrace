//
//  TournamentStore.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//  Integration: uses @Observable (like AuthService) instead of
//  Combine's ObservableObject, so views read it with @Environment.
//

import SwiftUI
import Observation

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
        if let id, players[id] != nil, players[id]?.name != name {
            players[id]?.name = name
            save()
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

    // MARK: Player actions

    func join(_ tournament: Tournament) throws {
        guard currentUserID != nil, let i = index(of: tournament.id), !isJoined(tournament) else { return }
        let phase = tournaments[i].currentPhase
        guard phase == .upcoming || phase == .lobbyOpen else { throw TournamentError.closed }
        guard !tournaments[i].isFull else { throw TournamentError.full }

        updateMe { $0.joinedIDs.insert(tournament.id) }
        refreshCount(i)
        save()
    }

    func leave(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), isJoined(tournament) else { return }
        updateMe {
            $0.joinedIDs.remove(tournament.id)
            $0.attempts[tournament.id] = nil
        }
        refreshCount(i)
        save()
    }

    func submit(choice: Int, for question: TournamentQuestion, in tournamentID: UUID) {
        updateMe { $0.attempts[tournamentID, default: Attempt()].answers[question.id] = choice }
        save()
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
        save()
        return finishedNow
    }

    // MARK: Admin actions

    func add(_ tournament: Tournament) {
        tournaments.append(tournament)
        save()
    }

    /// Cancelling keeps the record. Every account that joined sees a notice (see `notices`).
    func cancel(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), !tournaments[i].isCancelled else { return }
        tournaments[i].isCancelled = true
        save()
    }

    func setCapacity(_ value: Int, for tournament: Tournament) throws {
        guard let i = index(of: tournament.id) else { return }
        let joined = tournaments[i].participantCount
        guard value >= max(1, joined) else { throw TournamentError.capacityTooLow(joined) }
        tournaments[i].capacity = value
        save()
    }

    func reschedule(_ tournament: Tournament, to date: Date) {
        guard let i = index(of: tournament.id) else { return }
        tournaments[i].startsAt = date
        save()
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
        save()
    }

    func deleteQuestions(at offsets: IndexSet, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }
        tournaments[i].questions.remove(atOffsets: offsets)
        save()
    }

    func moveQuestions(from source: IndexSet, to destination: Int, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }
        tournaments[i].questions.move(fromOffsets: source, toOffset: destination)
        save()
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
        save()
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

    // MARK: Saving to the phone

    private struct Snapshot: Codable {
        var tournaments: [Tournament]
        var players: [String: PlayerEntry]
    }

    private func save() {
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
}
