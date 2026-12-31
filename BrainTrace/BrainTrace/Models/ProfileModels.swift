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

// Integration: month names come from today's date instead of a fixed "October".
enum RankingPeriod: String, CaseIterable, Identifiable {
    case thisMonth, previousMonth, allTime
    var id: String { rawValue }

    /// First and last moment counted (nil = no limit).
    var dateRange: (start: Date?, end: Date?) {
        let calendar = LeaderboardService.calendar
        let thisMonth = calendar.dateInterval(of: .month, for: Date())
        switch self {
        case .thisMonth:
            return (thisMonth?.start, nil)
        case .previousMonth:
            let start = thisMonth.flatMap { calendar.date(byAdding: .month, value: -1, to: $0.start) }
            return (start, thisMonth?.start)
        case .allTime:
            return (nil, nil)
        }
    }

    var shortName: String {
        switch self {
        case .thisMonth, .previousMonth:
            dateRange.start.map { LeaderboardService.monthName($0) } ?? ""
        case .allTime:
            "All time"
        }
    }

    var title: String {
        switch self {
        case .thisMonth:     "\(shortName) · This month"
        case .previousMonth: "\(shortName) · Previous month"
        case .allTime:       "All time · Lifetime points"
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
    let id: String
    let icon: String
    let title: String
    let detail: String
}

struct LeaderboardEntry: Identifiable {
    var id: String { uid.isEmpty ? name : uid }
    let name: String
    let subtitle: String
    let points: Int
    let isYou: Bool
    /// The player's account, so two players with the same name are listed separately.
    var uid: String = ""
}

struct RankedEntry: Identifiable {
    let rank: Int
    let entry: LeaderboardEntry
    var id: String { entry.id }
}
