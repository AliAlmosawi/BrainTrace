//
//  AchievementService.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

/// Supplies the player's match history.
/// The view model only talks to this protocol, so the on-device version can be
/// swapped for a Firestore version without changing any screen.
protocol AchievementServiceProtocol {
    func fetchMatchHistory() async throws -> [MatchRecord]
}

/// Integration (Sprint 3): reads the signed-in player's real, finished matches
/// from PlayerStore. The Sprint 1 sample history was removed, so a new account
/// starts with no matches and no badges.
final class AchievementService: AchievementServiceProtocol {
    func fetchMatchHistory() async throws -> [MatchRecord] {
        PlayerStore.shared.matches
    }
}
