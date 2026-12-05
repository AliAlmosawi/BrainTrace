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
    // TODO: replace placeholder data with Feature 1 (profile) and Feature 4 (tournaments)
    var user = UserSummary(displayName: "Ari Kim", handle: "@ari.k",
                           level: 8, title: "Curious mind", streakDays: 7)

    var nextTournament = TournamentSummary(
        title: "Build a better tomorrow",
        time: "Today, 18:00",
        theme: "Innovation · SDG 9",
        isOpen: true
    )

    var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:  return "Good morning"
        case 12..<18: return "Good afternoon"
        default:      return "Good evening"
        }
    }

    var firstName: String {
        user.displayName.split(separator: " ").first.map(String.init) ?? user.displayName
    }
}
