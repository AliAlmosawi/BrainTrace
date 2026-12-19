//
//  ProfileViewModel.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//
//  Integration (Sprint 3): every value comes from the signed-in player's own data
//  in PlayerStore. Nothing is pre-filled: a new account shows 0 matches, no streak,
//  no badges and an empty mastery chart until they actually play.
//

import SwiftUI
import Observation

@Observable
final class ProfileViewModel {
    let player: PlayerStore

    var masteryRange: MasteryRange = .sevenDays
    var audience: RankingAudience = .global
    var period: RankingPeriod = .thisMonth

    init(player: PlayerStore = .shared) {
        self.player = player
    }

    // MARK: Identity and stats

    var profile: PlayerProfile {
        PlayerProfile(displayName: player.displayName,
                      handle: player.handle,
                      level: player.level,
                      subjects: player.interestsText,
                      matches: player.matches.count,
                      accuracy: player.accuracyPercent,
                      streakDays: player.streak,
                      startingLevel: player.settings.startingLevel,
                      ceilingLevel: player.settings.ceilingLevel)
    }

    var hasPlayed: Bool { !player.matches.isEmpty }

    /// Badges the player has really unlocked (Mujtaba's achievement rules).
    var badges: [ProfileBadge] {
        player.unlockedAchievements.map { ProfileBadge(name: $0.title, icon: $0.iconName) }
    }

    /// The player's latest matches, newest first.
    var activity: [ActivityItem] {
        ProgressCalculator.trace(allRecords: player.matches, since: masteryRange.startDate, limit: 5)
            .map { entry in
                ActivityItem(id: entry.id.uuidString,
                             icon: player.matches.first { $0.id == entry.id }?.mode.iconName ?? "circle",
                             title: entry.title,
                             detail: entry.detail)
            }
    }

    // MARK: Challenge limits

    var ceilingSliderValue: Double {
        get { Double(player.settings.ceilingLevel) }
        set { player.settings.ceilingLevel = max(Int(newValue.rounded()), player.settings.startingLevel) }
    }

    // MARK: Mastery

    func mastery(for range: MasteryRange) -> [SubjectMastery] {
        let records = player.matches.filter { record in range.startDate.map { record.date >= $0 } ?? true }
        let scores = ProgressCalculator.masteryScores(in: records)
        // Order matters for the radar chart: top, right, bottom, left
        return QuizSubject.allCases.map { SubjectMastery(name: $0.rawValue, value: Double(scores[$0] ?? 0)) }
    }

    var currentMastery: [SubjectMastery] { mastery(for: masteryRange) }

    /// e.g. "Logic +9 this week", or nil when nothing changed.
    var biggestGainText: String? {
        guard let gain = ProgressCalculator.biggestGain(in: player.matches, since: masteryRange.startDate) else {
            return nil
        }
        return "\(gain.subject.rawValue) +\(gain.gain)"
    }

    var shareText: String {
        "I'm \(player.handle) on Brain Trace, Level \(player.level) with a \(player.streak)-day streak!"
    }

    // MARK: Rankings
    //
    // Only real accounts are ranked: every account that has played on this phone.
    // Online rankings across devices need the leaderboard in Firestore.

    /// Sorted leaderboard. Equal points share the same place (per the rules screen).
    var rankedLeaderboard: [RankedEntry] {
        guard audience == .global else { return [] }   // no friends list exists yet

        let range = period.dateRange
        var entries = PlayerStore.savedPlayers()
            .filter { $0.id != player.userID }
            .map { saved in
                LeaderboardEntry(name: saved.displayName,
                                 subtitle: ProgressCalculator.levelTitle(
                                    for: ProgressCalculator.level(forExperience:
                                        ProgressCalculator.experience(from: saved.matches))),
                                 points: PlayerStore.seasonPoints(in: saved.matches,
                                                                  from: range.start, to: range.end),
                                 isYou: false)
            }
            .filter { $0.points > 0 }

        // You are always listed, even with 0 points.
        entries.append(LeaderboardEntry(name: player.handle.isEmpty ? player.displayName : player.handle,
                                        subtitle: "You · \(player.levelTitle)",
                                        points: player.seasonPoints(from: range.start, to: range.end),
                                        isYou: true))

        let sorted = entries.sorted { $0.points != $1.points ? $0.points > $1.points : $0.isYou }
        var result: [RankedEntry] = []
        for (index, entry) in sorted.enumerated() {
            let rank = (index > 0 && sorted[index - 1].points == entry.points)
                ? result[index - 1].rank : index + 1
            result.append(RankedEntry(rank: rank, entry: entry))
        }
        return result
    }

    private var you: RankedEntry? { rankedLeaderboard.first { $0.entry.isYou } }

    var highlightTitle: String {
        guard audience == .global, let you else { return "No friends added yet" }
        return "#\(you.rank) of \(rankedLeaderboard.count) · \(player.handle)"
    }

    var highlightDetail: String {
        guard audience == .global, let you else {
            return "Friends arrive with the social features. Invite someone to play with you."
        }
        return you.entry.points == 0
            ? "No season points yet · \(period.shortName)"
            : "\(you.entry.points.formatted()) season points · \(period.shortName)"
    }

    var rankingsLinkDetail: String {
        let points = player.seasonPoints(from: RankingPeriod.thisMonth.dateRange.start)
        return points == 0 ? "No season points yet" : "\(points.formatted()) season points this month"
    }

    var listTitle: String { audience == .global ? "The learning leaders" : "Your learning circle" }

    var footnote: String {
        audience == .global
            ? "Ranked matches and tournaments earn season points. Practice is always unranked. Equal points share the same place. Shows accounts that have played on this device."
            : "Your friends will appear here once the friends feature is added."
    }

    /// "December season · Ends in 12 days"
    var seasonLine: String {
        let calendar = Calendar.current
        let now = Date()
        let month = now.formatted(.dateTime.month(.wide))
        guard let interval = calendar.dateInterval(of: .month, for: now) else { return "\(month) season" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: interval.end).day ?? 0
        return "\(month) season · Ends in \(days) \(days == 1 ? "day" : "days")"
    }
}

// MARK: - Helpers

extension MasteryRange {
    var startDate: Date? {
        switch self {
        case .sevenDays:  MasteryPeriod.sevenDays.startDate(from: Date())
        case .thirtyDays: MasteryPeriod.thirtyDays.startDate(from: Date())
        case .allTime:    nil
        }
    }
}

extension MatchMode {
    var iconName: String {
        switch self {
        case .room:        "person.3"
        case .tournament:  "trophy"
        case .botPractice: "dumbbell"
        }
    }
}
