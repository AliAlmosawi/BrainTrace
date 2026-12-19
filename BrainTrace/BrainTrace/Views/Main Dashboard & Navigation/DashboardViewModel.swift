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
        nextTournament = TournamentSummary(
            title: next.title,
            time: next.badge.capitalized,
            theme: "\(next.topic) · \(next.sdg)",
            isOpen: !isJoined(next) && !next.isFull
        )
    }
}
