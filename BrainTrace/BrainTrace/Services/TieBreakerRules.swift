//
//  TieBreakerRules.swift
//  BrainTrace
//
//  Feature #9 – Tie Breaker
//  Author: Mujtaba Albeladi (202408648)
//
//  The rules of the tie-breaker, as pure functions with no UI code:
//  1. Each round is one question with a time limit.
//  2. If only one player is correct, they win.
//  3. If both are correct, the faster one wins (by at least 0.1 s; smaller gaps are noise).
//  4. If neither wins the round, play another round, up to `maxRounds`.
//  5. After the last round, the lower total time on CORRECT answers wins (exact, no margin).
//     A wrong answer or timeout counts as the full time limit, so fast guessing never helps.
//  6. If the totals are exactly equal, the correct answer that was recorded first wins.
//     Answers are recorded one at a time, so this is always strict.
//  7. Only exception: if nobody answered any tie-breaker question correctly,
//     nobody earned the win and they share first place.
//

import Foundation

enum TieBreakerRules {
    static let timeLimit: TimeInterval = 20
    static let maxRounds = 3
    static let speedMargin: TimeInterval = 0.1
    static let bonusPoints = 100

    static func judge(question: TieBreakerQuestion,
                      player: RoundAnswer,
                      opponent: RoundAnswer,
                      opponentName: String,
                      isLastRound: Bool = false) -> RoundVerdict {
        let whatNext = isLastRound ? "That was the last round." : "Next round."
        let playerCorrect = player.isCorrect(for: question)
        let opponentCorrect = opponent.isCorrect(for: question)

        switch (playerCorrect, opponentCorrect) {
        case (true, false):
            return .won(by: .player, reason: "Only you answered correctly.")
        case (false, true):
            return .won(by: .opponent, reason: "Only \(opponentName) answered correctly.")
        case (false, false):
            return .undecided(reason: "Neither of you got it. \(whatNext)")
        case (true, true):
            let gap = abs(player.time - opponent.time)
            guard gap >= speedMargin else {
                return .undecided(reason: "Both correct at the same speed. \(whatNext)")
            }
            let gapText = String(format: "%.1f", gap)
            return player.time < opponent.time
                ? .won(by: .player, reason: "Both correct. You were \(gapText)s faster.")
                : .won(by: .opponent, reason: "Both correct. \(opponentName) was \(gapText)s faster.")
        }
    }

    /// Time that counts in the fallback: real time for a correct answer, the full limit otherwise.
    static func countedTime(_ answer: RoundAnswer, for question: TieBreakerQuestion) -> TimeInterval {
        answer.isCorrect(for: question) ? answer.time : timeLimit
    }

    /// Used only when every round was undecided.
    /// Returns a winner unless nobody answered any question correctly.
    static func fallback(rounds: [CompletedRound], opponentName: String) -> (winner: TieBreakerSide?, reason: String) {
        let count = rounds.count
        // An undecided round means both were wrong, or both correct at the same speed.
        let bothCorrectRounds = rounds.filter {
            $0.player.isCorrect(for: $0.question) && $0.opponent.isCorrect(for: $0.question)
        }
        guard !bothCorrectRounds.isEmpty else {
            return (nil, "No correct answers in \(count) rounds. You share first place.")
        }

        let playerTotal = rounds.reduce(0) { $0 + countedTime($1.player, for: $1.question) }
        let opponentTotal = rounds.reduce(0) { $0 + countedTime($1.opponent, for: $1.question) }

        if playerTotal != opponentTotal {
            let winner: TieBreakerSide = playerTotal < opponentTotal ? .player : .opponent
            let gapText = String(format: "%.2f", abs(playerTotal - opponentTotal))
            let who = winner == .player ? "You were" : "\(opponentName) was"
            return (winner, "Still level after \(count) rounds. \(who) \(gapText)s quicker on correct answers.")
        }

        // Exactly equal: the correct answer recorded first wins, checking the latest round first.
        let first = bothCorrectRounds.last?.firstRecorded ?? .player
        let who = first == .player ? "Your" : "\(opponentName)'s"
        return (first, "Identical times. \(who) correct answer was recorded first.")
    }
}
