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
    /// Integration: set when the tie happened in a quiz room (#3) and the other player is a real person.
    var room: TieBreakerRoomLink? = nil
}

/// Integration with Create & Join Quiz Room (#3).
/// Connects the tie-breaker to the real opponent through the room in Firestore.
/// Each player writes only their own choice and answers. Both phones judge the same answers
/// with TieBreakerRules, so they always agree on who won.
struct TieBreakerRoomLink {
    enum Vote: String {
        case accept     // "Extra Chance · I'm ready"
        case keep       // "Keep the tie · Finish"
        case left       // left during the sudden-death rounds
    }

    /// The room's invite code. Both phones use it to put the questions in the same order.
    let code: String
    /// Settles the near-impossible case of identical times to the millisecond the same way on both phones.
    let playerWinsExactTies: Bool
    let sendVote: (Vote) async -> Void
    /// Sends all of your answers so far, one per round.
    let sendAnswers: ([RoundAnswer]) async -> Void
    /// The id this match gets in the player's history, the same every time the room is opened.
    let matchID: UUID
    /// Called once the match is saved, with the winner (nil = shared first place).
    let onSaved: (TieBreakerSide?) -> Void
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
struct RoundAnswer: Hashable {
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
    /// Sample tied match for the Testing-mode rehearsal (real ties start from quiz room results, #3/#5).
    /// It is a rehearsal, so the result is not added to the player's real history.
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
