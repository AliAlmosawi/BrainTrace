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
    var badges: [Achievement] { player.badgesByRarity }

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

    /// Mastery today, the same numbers as in the recent trace.
    var currentMastery: [SubjectMastery] {
        let scores = ProgressCalculator.masteryScores(in: player.matches)
        // Order matters for the radar chart: top, right, bottom, left
        return QuizSubject.allCases.map { SubjectMastery(name: $0.rawValue, value: Double(scores[$0] ?? 0)) }
    }

    /// What the selected period changed, e.g. "Logic +12 · Tech -3".
    var masteryChangesText: String {
        guard let start = masteryRange.startDate else { return "From all your matches." }
        return "Last \(masteryRange.rawValue): "
            + (ProgressCalculator.masteryChanges(in: player.matches, since: start) ?? "no change")
    }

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
    // Only real accounts are ranked. Online: every player's points from Firestore
    // (LeaderboardFeed). Offline / before Firestore answers: accounts that have played on this phone.

    /// Sorted leaderboard. Equal points share the same place (per the rules screen).
    /// Friends: you and the players you added by handle (FriendStore), with their online points.
    var rankedLeaderboard: [RankedEntry] {
        let range = period.dateRange
        let feed = LeaderboardFeed.shared
        let friends = FriendStore.shared.friends
        var entries: [LeaderboardEntry]
        if audience == .friends {
            entries = friends.map { friend in
                let standing = feed.standings.first { $0.id == friend.id }
                return LeaderboardEntry(name: standing?.name ?? friend.handle,
                                        subtitle: standing?.levelTitle ?? "No ranked matches yet",
                                        points: standing?.points(for: period) ?? 0,
                                        isYou: false, uid: friend.id)
            }
        } else if feed.isLive {
            entries = feed.standings
                .filter { $0.id != player.userID }
                .map { LeaderboardEntry(name: $0.name, subtitle: $0.levelTitle,
                                        points: $0.points(for: period), isYou: false, uid: $0.id) }
                .filter { $0.points > 0 }
        } else {
            entries = PlayerStore.savedPlayers()
                .filter { $0.id != player.userID }
                .map { saved in
                    LeaderboardEntry(name: saved.displayName,
                                     subtitle: ProgressCalculator.levelTitle(
                                        for: ProgressCalculator.level(forExperience:
                                            ProgressCalculator.experience(from: saved.matches))),
                                     points: PlayerStore.seasonPoints(in: saved.matches,
                                                                      from: range.start, to: range.end),
                                     isYou: false, uid: saved.id)
                }
                .filter { $0.points > 0 }
        }

        // You are always listed, even with 0 points.
        entries.append(LeaderboardEntry(name: player.handle.isEmpty ? player.displayName : player.handle,
                                        subtitle: "You · \(player.levelTitle)",
                                        points: player.seasonPoints(from: range.start, to: range.end),
                                        isYou: true, uid: player.userID ?? "you"))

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
        guard let you else { return "No ranking yet" }
        if audience == .friends && FriendStore.shared.friends.isEmpty { return "No friends added yet" }
        // No points, no place: otherwise a new month starts with everyone at "#1".
        guard you.entry.points > 0 else {
            return period == .previousMonth ? "Not ranked in \(period.shortName)" : "Not ranked yet"
        }
        return "#\(you.rank) of \(rankedLeaderboard.filter { $0.entry.points > 0 }.count) · \(player.handle)"
    }

    var highlightDetail: String {
        guard let you else { return "" }
        if audience == .friends && FriendStore.shared.friends.isEmpty {
            return "Add a friend by their handle below, or invite someone to play with you."
        }
        guard you.entry.points > 0 else {
            return period == .previousMonth ? "You had no season points that month."
                                            : "Play a ranked match to join the rankings."
        }
        return "\(you.entry.points.formatted()) season points · \(period.shortName)"
    }

    var rankingsLinkDetail: String {
        let waiting = FriendStore.shared.incoming.count
        if waiting > 0 { return "\(waiting.counted("friend request")) waiting for you" }
        let points = player.seasonPoints(from: RankingPeriod.thisMonth.dateRange.start)
        return points == 0 ? "No season points yet" : "\(points.formatted()) season points this month"
    }

    var listTitle: String { audience == .global ? "The learning leaders" : "Your learning circle" }

    var footnote: String {
        audience == .global
            ? "Ranked matches and tournaments earn season points. Practice and own quizzes are unranked. Equal points share the same place."
              + (LeaderboardFeed.shared.isLive ? " Shows every Brain Trace player."
                                               : " Offline: showing accounts that have played on this device.")
            : "You and your friends. Their points come from the online rankings. Equal points share the same place."
    }

    /// "December season · Ends in 12 days"
    var seasonLine: String {
        let calendar = LeaderboardService.calendar
        let now = Date()
        let month = LeaderboardService.monthName(now)
        guard let interval = calendar.dateInterval(of: .month, for: now) else { return "\(month) season" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: interval.end).day ?? 0
        return "\(month) season · " + (days <= 1 ? "Ends today" : "Ends in \(days) days")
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
