//
//  DashboardViewModel.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 05/12/2026.
//

import SwiftUI
import Observation

@Observable
final class DashboardViewModel {
    // Integration: the player's name, level and streak come from PlayerStore
    // (see DashboardView); this view model only keeps the tournament row.
    private(set) var nextTournament: TournamentSummary?

    var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:  return "Good morning"
        case 12..<18: return "Good afternoon"
        default:      return "Good evening"
        }
    }

    /// The real tournament behind the "Up next" row, so tapping it opens its details.
    private(set) var nextTournamentID: UUID?

    /// Called by DashboardView whenever the tournaments or what you joined change.
    func refresh(tournaments: [Tournament], isJoined: (Tournament) -> Bool) {
        let open = tournaments.filter { [.upcoming, .lobbyOpen, .live].contains($0.currentPhase) }
        guard let next = open.min(by: { $0.startsAt < $1.startsAt }) else {
            nextTournamentID = nil
            nextTournament = nil
            return
        }
        nextTournamentID = next.id
        let phase = next.currentPhase
        // Joining is only possible before round 1 is drawn (same rule as TournamentStore.join).
        let canJoin = (phase == .upcoming || phase == .lobbyOpen) && !next.hasStarted
        nextTournament = TournamentSummary(
            title: next.title,
            time: phase == .live ? "Live now" : next.badge.capitalized,
            // Leave out empty parts so there's no stray "·".
            theme: [next.topic, next.sdg]
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: " · "),
            isOpen: canJoin && !isJoined(next) && !next.isFull
        )
    }
}
