//
//  ProgressCalculator.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//
//  All the rules that turn match history into progress:
//  XP and level, streaks, subject mastery and achievement unlocks.
//  Pure functions with no UI code, so every number on screen can be traced back here.
//

import Foundation

/// Time window chosen on the mastery history screen.
enum MasteryPeriod: String, CaseIterable, Identifiable {
    case sevenDays = "7 days"
    case thirtyDays = "30 days"
    case allTime = "All time"

    var id: String { rawValue }

    /// First moment included in the period, or nil for all time.
    func startDate(from now: Date) -> Date? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        switch self {
        case .sevenDays:  return calendar.date(byAdding: .day, value: -6, to: today)
        case .thirtyDays: return calendar.date(byAdding: .day, value: -29, to: today)
        case .allTime:    return nil
        }
    }
}

/// One line in the "Your recent trace" list.
struct TraceEntry: Identifiable {
    let id: UUID
    let date: Date
    let subject: QuizSubject
    let title: String
    let detail: String
    let masteryBefore: Int
    let masteryAfter: Int
    let masteryChange: Int
    /// Set when this line is a badge that was unlocked, not a match.
    var badgeIcon: String? = nil
    var isBadge: Bool { badgeIcon != nil }
}

/// The moment a badge was earned: the match that unlocked it, and when.
struct BadgeUnlock {
    let achievement: Achievement
    let date: Date
    let recordID: UUID

    /// The same every time it's worked out, and different from the match's own id.
    var traceID: UUID {
        var bytes = withUnsafeBytes(of: recordID.uuid) { Array($0) }
        for (i, byte) in achievement.id.utf8.enumerated() { bytes[i % 16] = bytes[i % 16] &* 31 &+ byte }
        return bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }
}

enum ProgressCalculator {

    // MARK: - XP and level

    /// 10 XP per correct answer × difficulty, plus 25 XP per win.
    static func experience(from records: [MatchRecord]) -> Int {
        records.reduce(0) { $0 + experience(for: $1) }
    }

    /// XP earned by one match. None from a player-made quiz: the author knows the answers.
    static func experience(for record: MatchRecord) -> Int {
        guard record.unranked != true else { return 0 }
        return record.questionsCorrect * record.difficultyLevel * 10 + (record.won ? 25 : 0)
    }

    /// Every 300 XP is one level, starting at level 1.
    static func level(forExperience xp: Int) -> Int {
        xp / 300 + 1
    }

    static func levelTitle(for level: Int) -> String {
        switch level {
        case ..<3:  return "Newcomer"
        case 3..<6: return "Quick Learner"
        case 6..<10: return "Curious Mind"
        default:    return "Scholar"
        }
    }

    /// Share of all questions answered correctly, 0.0 – 1.0.
    static func overallAccuracy(of allRecords: [MatchRecord]) -> Double {
        let records = allRecords.filter { $0.unranked != true }
        let total = records.reduce(0) { $0 + $1.questionsTotal }
        let correct = records.reduce(0) { $0 + $1.questionsCorrect }
        return total > 0 ? Double(correct) / Double(total) : 0
    }

    // MARK: - Streaks

    /// Days in a row with at least one match, ending today
    /// (or yesterday, so the streak isn't lost before today's first match).
    static func currentStreak(in records: [MatchRecord], now: Date = Date()) -> Int {
        let calendar = Calendar.current
        let playedDays = Set(records.map { calendar.startOfDay(for: $0.date) })
        var day = calendar.startOfDay(for: now)

        if !playedDays.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  playedDays.contains(yesterday) else { return 0 }
            day = yesterday
        }

        var streak = 0
        while playedDays.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    /// Longest run of consecutive played days in the whole history.
    static func longestStreak(in records: [MatchRecord]) -> Int {
        let calendar = Calendar.current
        let days = Set(records.map { calendar.startOfDay(for: $0.date) }).sorted()
        var longest = 0
        var current = 0
        var previousDay: Date?

        for day in days {
            if let previous = previousDay,
               let nextDay = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(day, inSameDayAs: nextDay) {
                current += 1
            } else {
                current = 1
            }
            longest = max(longest, current)
            previousDay = day
        }
        return longest
    }

    // MARK: - Mastery

    /// Mastery 0 – 100 for one subject:
    /// 70% difficulty-weighted accuracy + 30% consistency (matches played, full at 8).
    /// Accuracy counts in full from the 4th match, so one good match isn't mastery yet, and a
    /// right answer is worth more on harder questions (Easy 70%, Medium 80%, Hard 90%, Expert 100%),
    /// so Easy alone can't reach 100. Player-made quizzes don't count.
    static func mastery(of subject: QuizSubject, in records: [MatchRecord]) -> Int {
        let subjectRecords = records.filter { $0.subject == subject && $0.unranked != true }
        guard !subjectRecords.isEmpty else { return 0 }

        let weightedCorrect = subjectRecords.reduce(0.0) {
            $0 + Double($1.questionsCorrect * $1.difficultyLevel) * (0.6 + 0.1 * Double($1.difficultyLevel))
        }
        let weightedTotal = subjectRecords.reduce(0) { $0 + $1.questionsTotal * $1.difficultyLevel }
        let accuracy = weightedTotal > 0 ? weightedCorrect / Double(weightedTotal) : 0
        let buildUp = min(Double(subjectRecords.count) / 4.0, 1.0)
        let consistency = min(Double(subjectRecords.count) / 8.0, 1.0)

        return Int(((0.7 * accuracy * buildUp + 0.3 * consistency) * 100).rounded())
    }

    static func masteryScores(in records: [MatchRecord]) -> [QuizSubject: Int] {
        var scores: [QuizSubject: Int] = [:]
        for subject in QuizSubject.allCases {
            scores[subject] = mastery(of: subject, in: records)
        }
        return scores
    }

    /// The best mastery ever reached, so a badge earned with it is never taken away.
    static func bestMastery(of subject: QuizSubject, in records: [MatchRecord]) -> Int {
        var soFar: [MatchRecord] = []
        return records.filter { $0.subject == subject }.sorted { $0.date < $1.date }.reduce(0) { best, record in
            soFar.append(record)
            return max(best, mastery(of: subject, in: soFar))
        }
    }

    /// What changed since `start`, e.g. "Logic +12 · Tech -3". nil when nothing did.
    static func masteryChanges(in records: [MatchRecord], since start: Date?) -> String? {
        guard let start else { return nil }
        let before = records.filter { $0.date < start }
        let changes = QuizSubject.allCases.compactMap { subject -> String? in
            let change = mastery(of: subject, in: records) - mastery(of: subject, in: before)
            return change == 0 ? nil : "\(subject.rawValue) \(change > 0 ? "+" : "")\(change)"
        }
        return changes.isEmpty ? nil : changes.joined(separator: " · ")
    }

    /// The subject whose mastery rose most during the period, e.g. (Logic, 12).
    static func biggestGain(in allRecords: [MatchRecord], since start: Date?) -> (subject: QuizSubject, gain: Int)? {
        let before = allRecords.filter { record in
            guard let start else { return false }
            return record.date < start
        }
        var best: (subject: QuizSubject, gain: Int)?
        for subject in QuizSubject.allCases {
            let gain = mastery(of: subject, in: allRecords) - mastery(of: subject, in: before)
            if gain > 0, gain > (best?.gain ?? 0) {
                best = (subject, gain)
            }
        }
        return best
    }

    // MARK: - Recent trace

    /// Newest matches in the period, each with the subject mastery it led to
    /// and how much that match changed it. `includeBadges` also lists the badges unlocked.
    static func trace(allRecords: [MatchRecord], since start: Date?, limit: Int = 5,
                      includeBadges: Bool = false) -> [TraceEntry] {
        // Walk through history oldest → newest, keeping each subject's records so far.
        var historySoFar: [QuizSubject: [MatchRecord]] = [:]
        var entries: [TraceEntry] = []

        for record in allRecords.sorted(by: { $0.date < $1.date }) {
            let previous = historySoFar[record.subject, default: []]
            let masteryBefore = mastery(of: record.subject, in: previous)
            let updated = previous + [record]
            let masteryAfter = mastery(of: record.subject, in: updated)
            historySoFar[record.subject] = updated

            if let start, record.date < start { continue }

            let change = masteryAfter - masteryBefore
            let sign = change >= 0 ? "+" : ""
            entries.append(TraceEntry(
                id: record.id,
                date: record.date,
                subject: record.subject,
                title: "\(dayLabel(for: record.date)) · \(record.subjectName) \(record.mode.rawValue.lowercased())",
                detail: "\(record.questionsCorrect)/\(record.questionsTotal) correct"
                    + (record.customSubject == nil ? " · Mastery \(masteryAfter) (\(sign)\(change))" : " · Unranked")
                    + (record.wentToTieBreaker ? " · Tie-breaker" : ""),
                masteryBefore: masteryBefore,
                masteryAfter: masteryAfter,
                masteryChange: change
            ))
        }
        guard includeBadges else { return Array(entries.reversed().prefix(limit)) }

        let subjects = Dictionary(allRecords.map { ($0.id, $0.subject) }, uniquingKeysWith: { first, _ in first })
        let badges = badgeUnlocks(in: allRecords)
            .filter { unlock in start.map { unlock.date >= $0 } ?? true }
            .map { unlock in
                TraceEntry(id: unlock.traceID, date: unlock.date,
                           subject: subjects[unlock.recordID] ?? .logic,
                           title: "\(dayLabel(for: unlock.date)) · \(unlock.achievement.title)",
                           detail: "\(unlock.achievement.detail) · Badge unlocked",
                           masteryBefore: 0, masteryAfter: 0, masteryChange: 0,
                           badgeIcon: unlock.achievement.iconName)
            }
        // Newest first. Badges come first in the list, so at the same date they stay above the match.
        let newestFirst = (badges + entries.reversed()).enumerated()
            .sorted { $0.element.date != $1.element.date ? $0.element.date > $1.element.date : $0.offset < $1.offset }
            .map(\.element)
        return Array(newestFirst.prefix(limit))
    }

    /// Replays the history from the first match to the last, and notes when each badge was first unlocked.
    static func badgeUnlocks(in records: [MatchRecord]) -> [BadgeUnlock] {
        var soFar: [MatchRecord] = []
        var unlocked = Set<String>()
        var unlocks: [BadgeUnlock] = []
        for record in records.sorted(by: { $0.date < $1.date }) {
            soFar.append(record)
            for achievement in achievements(from: soFar)
            where achievement.isUnlocked && unlocked.insert(achievement.id).inserted {
                unlocks.append(BadgeUnlock(achievement: achievement, date: record.date, recordID: record.id))
            }
        }
        return unlocks
    }

    static func dayLabel(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    // MARK: - Achievements

    /// Every achievement with its progress worked out from the match history.
    /// Matches on player-made quizzes only count towards the daily streak.
    static func achievements(from allRecords: [MatchRecord]) -> [Achievement] {
        let records = allRecords.filter { $0.unranked != true }
        let wins = records.filter { $0.won }.count
        let perfectMatches = records.filter { $0.isPerfect }.count
        let logicHighTier = records.filter { $0.subject == .logic && $0.isHighTierSolve }.count
        let subjectsPlayed = Set(records.map { $0.subject }).count
        let tournamentMatches = records.filter { $0.mode == .tournament }.count
        let tieBreakerWins = records.filter { $0.tieBreakerWon == true }.count

        // One badge for every tournament finished in the top 3, newest first ("Others" topics too).
        let cups = allRecords.sorted { $0.date > $1.date }.compactMap { record -> Achievement? in
            guard record.mode == .tournament, let place = record.tournamentPlace, (1...3).contains(place) else { return nil }
            return .tournament(id: record.id.uuidString, place: place, name: record.tournamentTitle ?? "a tournament")
        }

        return cups + [
            Achievement(id: "logic-vanguard", title: "Logic Vanguard",
                        detail: "Get 70% right in 5 Hard or Expert Logic matches", iconName: "brain.head.profile",
                        target: 5, progress: logicHighTier),
            Achievement(id: "seven-day-explorer", title: "7-day Explorer",
                        detail: "A full week of showing up", iconName: "flame",
                        target: 7, progress: longestStreak(in: allRecords)),
            Achievement(id: "first-victory", title: "First Victory",
                        detail: "Win your first match", iconName: "trophy",
                        target: 1, progress: wins),
            Achievement(id: "sharp-shooter", title: "Sharp Shooter",
                        detail: "Every answer right in one match", iconName: "scope",
                        target: 1, progress: perfectMatches),
            Achievement(id: "all-rounder", title: "All-Rounder",
                        detail: "Play all four subjects", iconName: "circle.grid.2x2",
                        target: QuizSubject.allCases.count, progress: subjectsPlayed),
            Achievement(id: "tournament-regular", title: "Tournament Regular",
                        detail: "Play in 5 tournaments", iconName: "flag.checkered",
                        target: 5, progress: tournamentMatches),
            Achievement(id: "clutch-finisher", title: "Clutch Finisher",
                        detail: "Win a tie-breaker", iconName: "bolt.shield",
                        target: 1, progress: tieBreakerWins),
            Achievement(id: "history-buff", title: "History Buff",
                        detail: "Reach 60 mastery in History", iconName: "books.vertical",
                        target: 60, progress: bestMastery(of: .history, in: records)),
            Achievement(id: "marathon-mind", title: "Marathon Mind",
                        detail: "Play 50 matches", iconName: "figure.run",
                        target: 50, progress: records.count),
        ]
    }
}
