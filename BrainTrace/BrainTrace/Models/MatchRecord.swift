//
//  MatchRecord.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

/// The four subjects shown on the mastery radar chart.
enum QuizSubject: String, CaseIterable, Identifiable, Codable {
    case logic = "Logic"
    case science = "Science"
    case history = "History"
    case tech = "Tech"

    var id: String { rawValue }
}

/// Where a match was played. Each value comes from another feature of the app.
enum MatchMode: String, Codable {
    case room = "Quiz room"            // #3 Create & Join Quiz Room
    case tournament = "Tournament"     // #4 Tournaments
    case botPractice = "Bot practice"  // #8 AI Coach & Bot Practice
}

/// One finished match. Achievements, level, streak and mastery
/// are all calculated from a list of these.
struct MatchRecord: Identifiable, Codable, Hashable {
    let id: UUID
    let date: Date
    let subject: QuizSubject
    let mode: MatchMode
    /// 1 = easy, 2 = medium, 3 = hard, 4 = expert.
    /// Matches the raw values of `Difficulty` in Feature 8 so the two can be joined after merging.
    let difficultyLevel: Int
    let questionsCorrect: Int
    let questionsTotal: Int
    var won: Bool
    /// nil = the match did not go to a tie-breaker (#9).
    /// true / false = it did, and the player won / lost it.
    var tieBreakerWon: Bool? = nil
    /// Integration: true when the player finished level with someone else for first place
    /// (a room tie, or "Keep the tie" in the tie-breaker). Counts as a win.
    var sharedFirst: Bool? = nil

    /// true for a room that played someone's own quiz: the author knows the answers,
    /// so like practice it gives no season points and no win.
    var unranked: Bool? = nil

    /// The typed topic of an "Others" quiz, e.g. "Football" (`subject` is then just a stand-in).
    /// Those are always unranked, so they never count towards a subject's mastery.
    var customSubject: String? = nil

    /// Tournaments: 1, 2 or 3 once the final has been played, and the tournament's name. Gives a badge.
    var tournamentPlace: Int? = nil
    var tournamentTitle: String? = nil

    var subjectName: String { customSubject ?? subject.rawValue }

    /// Counts for season points and the rankings.
    var isRanked: Bool { mode != .botPractice && unranked != true }

    var wentToTieBreaker: Bool { tieBreakerWon != nil }

    /// Share of questions answered correctly, 0.0 – 1.0.
    var accuracy: Double {
        guard questionsTotal > 0 else { return 0 }
        return Double(questionsCorrect) / Double(questionsTotal)
    }

    /// "High-tier" = hard or expert with at least 70% correct.
    var isHighTierSolve: Bool {
        difficultyLevel >= 3 && accuracy >= 0.7
    }

    /// Every question correct.
    var isPerfect: Bool {
        questionsTotal > 0 && questionsCorrect == questionsTotal
    }
}
