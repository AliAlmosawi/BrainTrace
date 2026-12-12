//
//  TournamentStore.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//  Integrated from the Tournaments feature branch; uses @Observable
//  (like AuthService) instead of Combine's ObservableObject.
//

import Foundation
import Observation

enum TournamentError: LocalizedError {
    case closed, full

    var errorDescription: String? {
        switch self {
        case .closed: "This tournament isn't open for joining."
        case .full: "This tournament is full."
        }
    }
}

/// Local tournament data, saved on the phone (UserDefaults) for now.
@Observable
final class TournamentStore {
    private(set) var tournaments: [Tournament] = []
    private(set) var joinedIDs: Set<UUID> = []

    @ObservationIgnored private let storageKey = "braintrace.tournaments.v1"

    /// `seed` is only used the very first time the app runs.
    init(seed: [Tournament] = []) {
        if !load() {
            tournaments = seed
            save()
        }
    }

    func isJoined(_ tournament: Tournament) -> Bool {
        joinedIDs.contains(tournament.id)
    }

    // MARK: Player actions

    func join(_ tournament: Tournament) throws {
        guard let index = tournaments.firstIndex(where: { $0.id == tournament.id }),
              !joinedIDs.contains(tournament.id) else { return }
        guard tournaments[index].status == .published else { throw TournamentError.closed }
        guard !tournaments[index].isFull else { throw TournamentError.full }

        tournaments[index].participantCount += 1
        joinedIDs.insert(tournament.id)
        save()
    }

    func leave(_ tournament: Tournament) {
        guard let index = tournaments.firstIndex(where: { $0.id == tournament.id }),
              joinedIDs.contains(tournament.id) else { return }

        tournaments[index].participantCount = max(0, tournaments[index].participantCount - 1)
        joinedIDs.remove(tournament.id)
        save()
    }

    // MARK: Admin actions

    func add(_ tournament: Tournament) {
        tournaments.append(tournament)
        save()
    }

    func cancel(_ tournament: Tournament) {
        guard let index = tournaments.firstIndex(where: { $0.id == tournament.id }) else { return }
        tournaments[index].status = .cancelled
        save()
    }

    func reset(to newTournaments: [Tournament]) {
        tournaments = newTournaments
        joinedIDs = []
        save()
    }

    // MARK: Saving to the phone

    private struct Snapshot: Codable {
        var tournaments: [Tournament]
        var joinedIDs: Set<UUID>
    }

    private func save() {
        let snapshot = Snapshot(tournaments: tournaments, joinedIDs: joinedIDs)
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() -> Bool {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return false }
        tournaments = snapshot.tournaments
        joinedIDs = snapshot.joinedIDs
        return true
    }
}
