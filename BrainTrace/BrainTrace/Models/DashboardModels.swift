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

struct TournamentSummary {
    let title: String
    let time: String
    let theme: String
    let isOpen: Bool
}
