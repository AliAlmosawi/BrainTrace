//
//  DashboardModels.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 05/12/2026.
//

import Foundation

enum AppTab: Hashable {
    case home, play, tournaments, profile
}

struct UserSummary {
    let displayName: String
    let handle: String
    let level: Int
    let title: String
    let streakDays: Int

    var initials: String {
        displayName.split(separator: " ")
            .compactMap { $0.first }
            .prefix(2)
            .map(String.init)
            .joined()
            .uppercased()
    }
}

struct TournamentSummary {
    let title: String
    let time: String
    let theme: String
    let isOpen: Bool
}
