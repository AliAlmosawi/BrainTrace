//
//  AchievementService.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

/// Supplies the player's match history.
/// The view model only talks to this protocol, so the sample version used
/// in Sprint 1 can be swapped for a Firestore version without changing any screen.
protocol AchievementServiceProtocol {
    func fetchMatchHistory() async throws -> [MatchRecord]
}

/// Sprint 1 version: returns sample match history relative to today.
/// Sprint 2: replace with a Firestore read of users/{uid}/matches,
/// written by the match features (#3, #4, #8).
final class AchievementService: AchievementServiceProtocol {

    func fetchMatchHistory() async throws -> [MatchRecord] {
        // Sprint 2: shared in-app store, so tie-breaker results appear here.
        MatchHistoryStore.shared.records
    }

    /// (days ago, subject, mode, difficulty 1–4, correct, total, won)
    private typealias Row = (Int, QuizSubject, MatchMode, Int, Int, Int, Bool)

    private static let rows: [Row] = [
        // Last 7 days – played every day (gives a 7-day streak)
        (0, .logic,   .tournament,  3, 9, 10, true),
        (0, .logic,   .room,        3, 8, 10, true),
        (1, .logic,   .room,        3, 8, 10, true),
        (1, .science, .botPractice, 2, 6, 10, false),
        (2, .tech,    .room,        2, 9, 10, true),
        (3, .logic,   .tournament,  4, 7, 10, true),
        (3, .history, .room,        1, 5, 10, false),
        (4, .science, .room,        2, 7, 10, true),
        (5, .tech,    .botPractice, 3, 10, 10, true),
        (6, .logic,   .room,        3, 7, 10, false),
        (6, .science, .room,        2, 8, 10, true),
        // 8 – 30 days ago
        (9,  .history, .room,        2, 4, 10, false),
        (11, .tech,    .tournament,  3, 8, 10, true),
        (12, .logic,   .room,        2, 6, 10, false),
        (14, .science, .room,        3, 6, 10, false),
        (16, .tech,    .room,        2, 8, 10, true),
        (18, .history, .botPractice, 1, 6, 10, true),
        (20, .logic,   .room,        2, 5, 10, false),
        (22, .science, .tournament,  2, 7, 10, true),
        (25, .tech,    .room,        3, 7, 10, true),
        (28, .logic,   .room,        1, 7, 10, true),
        // Older than 30 days
        (34, .logic,   .room,        1, 5, 10, false),
        (37, .science, .room,        1, 6, 10, true),
        (41, .history, .room,        1, 3, 10, false),
        (45, .tech,    .botPractice, 1, 6, 10, true),
        (52, .logic,   .room,        1, 4, 10, false),
        (60, .science, .room,        2, 5, 10, false),
    ]

    static func sampleHistory(relativeTo now: Date) -> [MatchRecord] {
        let calendar = Calendar.current
        return rows.map { row in
            let (daysAgo, subject, mode, difficulty, correct, total, won) = row
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
            return MatchRecord(id: UUID(),
                               date: date,
                               subject: subject,
                               mode: mode,
                               difficultyLevel: difficulty,
                               questionsCorrect: correct,
                               questionsTotal: total,
                               won: won,
                               // One sample match went to a tie-breaker and was lost.
                               tieBreakerWon: (daysAgo == 3 && subject == .history) ? false : nil)
        }
    }
}
