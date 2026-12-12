//
//  ProfileViewModel.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import SwiftUI
import Observation

@Observable
final class ProfileViewModel {
    // TODO: replace placeholder data with Firebase (Features 1, 5, 10)
    var profile = PlayerProfile(
        displayName: "Ari Kim", handle: "@ari.k", level: 8,
        subjects: "Logic · Science · Tech",
        matches: 42, accuracy: 76, streakDays: 7,
        startingLevel: 2, ceilingLevel: 4
    )

    var masteryRange: MasteryRange = .sevenDays
    var audience: RankingAudience = .global
    var period: RankingPeriod = .thisMonth

    let badges = [
        ProfileBadge(name: "Logic Vanguard", icon: "shield"),
        ProfileBadge(name: "7-day Explorer", icon: "flame"),
        ProfileBadge(name: "Team Thinker", icon: "person.2")
    ]

    let activity = [
        ActivityItem(icon: "shield", title: "Today · Logic Vanguard",
                     detail: "5 high-tier tests solved · Mastery 78 (+4)"),
        ActivityItem(icon: "chart.line.uptrend.xyaxis", title: "Yesterday · Evidence matters",
                     detail: "Logic match · 8/10 correct · Mastery 74 (+5)"),
        ActivityItem(icon: "lightbulb", title: "Oct 15 · A stronger foundation",
                     detail: "Guided practice · 3/3 correct · Mastery 69 (+3)")
    ]

    // MARK: Challenge limits
    var ceilingSliderValue: Double {
        get { Double(profile.ceilingLevel) }
        set { profile.ceilingLevel = max(Int(newValue.rounded()), profile.startingLevel) }
    }

    // MARK: Mastery
    func mastery(for range: MasteryRange) -> [SubjectMastery] {
        let values: [Double]
        switch range {
        case .sevenDays:  values = [78, 68, 42, 80]
        case .thirtyDays: values = [74, 66, 40, 77]
        case .allTime:    values = [70, 62, 38, 72]
        }
        // Order matters for the radar chart: top, right, bottom, left
        return zip(["Logic", "Science", "History", "Tech"], values)
            .map { SubjectMastery(name: $0, value: $1) }
    }

    var currentMastery: [SubjectMastery] { mastery(for: masteryRange) }

    var shareText: String {
        "I'm \(profile.handle) on Brain Trace, Level \(profile.level) with a \(profile.streakDays)-day streak!"
    }

    // MARK: Rankings
    private static let globalSeed = [
        LeaderboardEntry(name: "Nora S.", subtitle: "Curious mind", points: 6420, isYou: false),
        LeaderboardEntry(name: "Eli", subtitle: "Curious mind", points: 6180, isYou: false),
        LeaderboardEntry(name: "Sana Z.", subtitle: "Curious mind", points: 6040, isYou: false),
        LeaderboardEntry(name: "Theo R.", subtitle: "Curious mind", points: 5920, isYou: false),
        LeaderboardEntry(name: "Jo M.", subtitle: "Curious mind", points: 5880, isYou: false)
    ]

    private static let friendsSeed = [
        LeaderboardEntry(name: "Maya", subtitle: "Logic explorer", points: 3120, isYou: false),
        LeaderboardEntry(name: "@ari.k", subtitle: "You · Global #128", points: 2840, isYou: true),
        LeaderboardEntry(name: "Jules", subtitle: "Curious mind", points: 2610, isYou: false),
        LeaderboardEntry(name: "Rin", subtitle: "Science thinker", points: 2480, isYou: false),
        LeaderboardEntry(name: "Omar", subtitle: "Tech explorer", points: 2200, isYou: false)
    ]

    /// Sorted leaderboard. Equal points share the same place (per the rules screen).
    var rankedLeaderboard: [RankedEntry] {
        let source = audience == .global ? Self.globalSeed : Self.friendsSeed
        let sorted = source
            .map { LeaderboardEntry(name: $0.name, subtitle: $0.subtitle,
                                    points: Int(Double($0.points) * period.factor),
                                    isYou: $0.isYou) }
            .sorted { $0.points > $1.points }

        var result: [RankedEntry] = []
        for (index, entry) in sorted.enumerated() {
            let rank = (index > 0 && sorted[index - 1].points == entry.points)
                ? result[index - 1].rank : index + 1
            result.append(RankedEntry(rank: rank, entry: entry))
        }
        return result
    }

    var friendRank: Int {
        rankedLeaderboard.first { $0.entry.isYou }?.rank ?? 0
    }

    var highlightTitle: String {
        audience == .global ? "#128 · \(profile.handle)" : "#\(friendRank) among your friends"
    }

    var highlightDetail: String {
        audience == .global
            ? "2,840 season points · Top 8%"
            : "Global #128 · 86 points from your last match"
    }

    var listTitle: String { audience == .global ? "The learning leaders" : "Your learning circle" }

    var footnote: String {
        audience == .global
            ? "Ranked matches earn season points. Practice is always unranked. Equal points share the same place."
            : "Same October points. A smaller circle to grow with. Equal points share the same place."
    }
}
