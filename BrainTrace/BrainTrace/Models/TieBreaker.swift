//
//  TieBreaker.swift
//  BrainTrace
//
//  Feature #9 – Tie Breaker
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

/// The match that ended level and needs a tie-breaker.
struct TiedMatch {
    let subject: QuizSubject
    let mode: MatchMode
    let opponentName: String
    let points: Int                // both players' points, e.g. 920
    let questionsTotal: Int        // e.g. 10
    let questionsCorrect: Int      // the player's correct answers in the match
    let difficultyLevel: Int       // 1–4, same scale as MatchRecord
    let thirdPlace: String?        // e.g. "Jules · 760", if there was a third player
    /// Integration: a rehearsal (the Testing-mode sample) is never saved to the player's history.
    var isRehearsal = false
}

/// One sudden-death question.
struct TieBreakerQuestion: Identifiable {
    let id = UUID()
    let subject: QuizSubject
    let text: String
    let options: [String]
    let correctIndex: Int
}

/// What one player did in a round. `choice == nil` means they ran out of time.
struct RoundAnswer {
    let choice: Int?
    let time: TimeInterval         // seconds taken; equals the time limit on a timeout

    func isCorrect(for question: TieBreakerQuestion) -> Bool {
        choice == question.correctIndex
    }
}

enum TieBreakerSide {
    case player, opponent
}

/// Result of judging one round.
enum RoundVerdict {
    case won(by: TieBreakerSide, reason: String)
    case undecided(reason: String)

    var winner: TieBreakerSide? {
        if case .won(let side, _) = self { return side }
        return nil
    }

    var reason: String {
        switch self {
        case .won(_, let reason), .undecided(let reason): return reason
        }
    }
}

/// A finished round, kept for the summary screen.
struct CompletedRound: Identifiable {
    let id = UUID()
    let number: Int
    let question: TieBreakerQuestion
    let player: RoundAnswer
    let opponent: RoundAnswer
    let verdict: RoundVerdict
    /// Whose answer was recorded first. Always strict, even at the same millisecond.
    /// nil only when neither player answered (both timed out).
    let firstRecorded: TieBreakerSide?
}

/// Final result of the whole tie-breaker.
struct TieBreakerOutcome {
    /// nil only if neither player answered any question (both forfeit; the match stays a draw).
    let winner: TieBreakerSide?
    let decidedBy: String
    let rounds: [CompletedRound]
}

extension TiedMatch {
    /// Sample tied match used until the quiz room (#3) and match results (#5) trigger the tie-breaker.
    /// Testing mode only: it is a rehearsal, so the result is not added to the player's real history.
    static let sample = TiedMatch(subject: .logic,
                                  mode: .room,
                                  opponentName: "Maya",
                                  points: 920,
                                  questionsTotal: 10,
                                  questionsCorrect: 9,
                                  difficultyLevel: 3,
                                  thirdPlace: "Jules · 760",
                                  isRehearsal: true)
}
