//
//  TournamentStore.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

import SwiftUI
import Combine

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

@MainActor
final class TournamentStore: ObservableObject {
    @Published private(set) var tournaments: [Tournament] = []
    @Published private(set) var joinedIDs: Set<UUID> = []
    @Published private(set) var attempts: [UUID: Attempt] = [:]
    @Published private(set) var notices: [TournamentNotice] = []

    private let storageKey = "braintrace.tournaments.v2"

    /// `seed` is only used the very first time the app runs.
    init(seed: [Tournament] = []) {
        if !load() {
            tournaments = seed
            save()
        }
    }

    // MARK: Lookups

    func tournament(_ id: UUID) -> Tournament? { tournaments.first { $0.id == id } }
    func isJoined(_ tournament: Tournament) -> Bool { joinedIDs.contains(tournament.id) }
    func attempt(for id: UUID) -> Attempt { attempts[id] ?? Attempt() }

    func canEditQuestions(_ tournament: Tournament) -> Bool {
        tournament.currentPhase == .upcoming || tournament.currentPhase == .lobbyOpen
    }

    private func index(of id: UUID) -> Int? { tournaments.firstIndex { $0.id == id } }

    // MARK: Player actions

    func join(_ tournament: Tournament) throws {
        guard let i = index(of: tournament.id), !joinedIDs.contains(tournament.id) else { return }
        let phase = tournaments[i].currentPhase
        guard phase == .upcoming || phase == .lobbyOpen else { throw TournamentError.closed }
        guard !tournaments[i].isFull else { throw TournamentError.full }

        tournaments[i].participantCount += 1
        joinedIDs.insert(tournament.id)
        save()
        scheduleAlerts(for: tournaments[i])
    }

    func leave(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), joinedIDs.contains(tournament.id) else { return }
        tournaments[i].participantCount = max(0, tournaments[i].participantCount - 1)
        joinedIDs.remove(tournament.id)
        attempts[tournament.id] = nil
        save()
        NotificationService.shared.cancelAlerts(tournamentID: tournament.id)
    }

    private func scheduleAlerts(for t: Tournament) {
        NotificationService.shared.scheduleAlerts(tournamentID: t.id, title: t.title,
                                                  lobbyOpensAt: t.lobbyOpensAt, startsAt: t.startsAt)
    }

    func submit(choice: Int, for question: Question, in tournamentID: UUID) {
        var attempt = attempt(for: tournamentID)
        attempt.answers[question.id] = choice
        attempts[tournamentID] = attempt
        save()
    }

    func advance(in tournamentID: UUID) {
        guard let t = tournament(tournamentID) else { return }
        var attempt = attempt(for: tournamentID)
        attempt.currentIndex += 1
        if attempt.currentIndex >= t.questions.count { attempt.isFinished = true }
        attempts[tournamentID] = attempt
        save()
    }

    // MARK: Admin actions

    func add(_ tournament: Tournament) {
        tournaments.append(tournament)
        save()
    }

    /// Cancelling keeps the record and leaves a notice for players who joined.
    func cancel(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), !tournaments[i].isCancelled else { return }
        tournaments[i].isCancelled = true

        // On this device the only "joined player" is the local one.
        if joinedIDs.contains(tournament.id) {
            notices.append(TournamentNotice(
                tournamentTitle: tournament.title,
                message: "The organizer cancelled this tournament, so your place has been released."
            ))
        }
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
    func saveQuestion(_ question: Question, in tournamentID: UUID) throws {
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

    func markSeen(_ notice: TournamentNotice) {
        guard let i = notices.firstIndex(where: { $0.id == notice.id }), !notices[i].seen else { return }
        notices[i].seen = true
        save()
    }

    // MARK: Results

    /// DEMO SEAM: with real accounts this would read every player's saved answers.
    func results(for tournament: Tournament) -> TournamentResults {
        DemoResults.build(for: tournament,
                          you: joinedIDs.contains(tournament.id) ? attempt(for: tournament.id) : nil)
    }

    func reset(to newTournaments: [Tournament]) {
        tournaments = newTournaments
        joinedIDs = []
        attempts = [:]
        notices = []
        save()
    }

    // MARK: Saving to the phone

    private struct Snapshot: Codable {
        var tournaments: [Tournament]
        var joinedIDs: Set<UUID>
        var attempts: [UUID: Attempt]
        var notices: [TournamentNotice]
    }

    private func save() {
        let snapshot = Snapshot(tournaments: tournaments, joinedIDs: joinedIDs,
                                attempts: attempts, notices: notices)
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() -> Bool {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return false }
        tournaments = snapshot.tournaments
        joinedIDs = snapshot.joinedIDs
        attempts = snapshot.attempts
        notices = snapshot.notices
        return true
    }
}
