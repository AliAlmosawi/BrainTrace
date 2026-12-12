//
//  ProfileModels.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import Foundation

enum MasteryRange: String, CaseIterable, Identifiable {
    case sevenDays = "7 days"
    case thirtyDays = "30 days"
    case allTime = "All time"
    var id: String { rawValue }

    var caption: String {
        switch self {
        case .sevenDays:  "0–100 · Last 7 days"
        case .thirtyDays: "0–100 · Last 30 days"
        case .allTime:    "0–100 · All time"
        }
    }
}

enum RankingAudience: String, CaseIterable, Identifiable {
    case global = "Global"
    case friends = "Friends"
    var id: String { rawValue }
}

enum RankingPeriod: String, CaseIterable, Identifiable {
    case thisMonth = "October · This month"
    case previousMonth = "September · Previous month"
    case allTime = "All time · Lifetime points"
    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .thisMonth:     "October"
        case .previousMonth: "September"
        case .allTime:       "All time"
        }
    }

    // Placeholder scaling until real data exists
    var factor: Double {
        switch self {
        case .thisMonth:     1.0
        case .previousMonth: 0.92
        case .allTime:       5.4
        }
    }
}

struct PlayerProfile {
    var displayName: String
    var handle: String
    var level: Int
    var subjects: String
    var matches: Int
    var accuracy: Int
    var streakDays: Int
    var startingLevel: Int
    var ceilingLevel: Int

    var initials: String {
        displayName.split(separator: " ")
            .compactMap { $0.first }
            .prefix(2)
            .map(String.init)
            .joined()
            .uppercased()
    }
}

struct SubjectMastery: Identifiable {
    var id: String { name }
    let name: String
    let value: Double // 0...100
}

struct ProfileBadge: Identifiable {
    var id: String { name }
    let name: String
    let icon: String // SF Symbol
}

struct ActivityItem: Identifiable {
    var id: String { title }
    let icon: String
    let title: String
    let detail: String
}

struct LeaderboardEntry: Identifiable {
    var id: String { name }
    let name: String
    let subtitle: String
    let points: Int
    let isYou: Bool
}

struct RankedEntry: Identifiable {
    let rank: Int
    let entry: LeaderboardEntry
    var id: String { entry.id }
}
