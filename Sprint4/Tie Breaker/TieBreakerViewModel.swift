//
//  TieBreakerViewModel.swift
//  BrainTrace
//
//  Feature #9 – Tie Breaker (Figma 14)
//  Author: Mujtaba Albeladi (202408648)
//
//  Runs one tie-breaker: the Extra Chance offer, the timed sudden-death rounds,
//  judging each round with TieBreakerRules, and recording the result so
//  Achievements (#10) can unlock badges from it.
//

import Foundation
import Combine

final class TieBreakerViewModel: ObservableObject {

    enum Phase {
        case offer          // 01 · Accept or keep the tie
        case question       // 02 · Sudden death
        case roundResult    // after each round
        case finished       // 03 · Result (and badge unlock)
        case keptTie        // player chose "Keep the tie"
    }

    // MARK: - State

    @Published private(set) var phase: Phase = .offer
    @Published private(set) var roundNumber = 0
    @Published private(set) var currentQuestion: TieBreakerQuestion?
    @Published var selectedChoice: Int?
    @Published private(set) var remaining: TimeInterval = TieBreakerRules.timeLimit
    @Published private(set) var opponentHasAnswered = false
    @Published private(set) var rounds: [CompletedRound] = []
    @Published private(set) var outcome: TieBreakerOutcome?
    @Published private(set) var newlyUnlocked: [Achievement] = []
    @Published private(set) var showcaseMessage: String?
    /// True when the opponent chose to keep the tie (Sprint 3).
    @Published private(set) var opponentDeclined = false

    let match: TiedMatch

    private let service: TieBreakerServiceProtocol
    private let store: PlayerStore
    private var questions: [TieBreakerQuestion] = []
    private var opponentAnswer: RoundAnswer?
    private var roundStart = Date()
    private var timerTask: Task<Void, Never>?

    init(match: TiedMatch,
         service: TieBreakerServiceProtocol = TieBreakerService(),
         store: PlayerStore = .shared) {
        self.match = match
        self.service = service
        self.store = store
    }

    // MARK: - Values for the screens

    var maxRounds: Int { TieBreakerRules.maxRounds }
    var timeLimit: TimeInterval { TieBreakerRules.timeLimit }
    var lastRound: CompletedRound? { rounds.last }

    var timerText: String {
        String(format: "00:%02d", Int(remaining.rounded(.up)))
    }

    /// Points after the bonus, for the result screen.
    var playerFinalPoints: Int { match.points + (outcome?.winner == .player ? TieBreakerRules.bonusPoints : 0) }
    var opponentFinalPoints: Int { match.points + (outcome?.winner == .opponent ? TieBreakerRules.bonusPoints : 0) }

    /// Is the round over and was it the last one?
    var isDecided: Bool {
        guard let last = lastRound else { return false }
        return last.verdict.winner != nil || rounds.count >= maxRounds
    }

    // MARK: - 01 · Offer

    /// Extra Chance only starts if both players agree. If the opponent declines,
    /// the tie stands for both: nobody can be forced into a tie-breaker.
    func acceptExtraChance() {
        guard service.opponentAcceptsExtraChance() else {
            opponentDeclined = true
            recordMatch(won: false, tieBreakerWon: nil)
            phase = .keptTie
            return
        }
        questions = service.questions(for: match.subject)
        startNextRound()
    }

    /// "Keep the tie · Finish": the shared place stands, by the player's choice.
    func keepTie() {
        recordMatch(won: false, tieBreakerWon: nil)
        phase = .keptTie
    }

    // MARK: - 02 · Sudden death

    func lockInAnswer() {
        guard phase == .question, let choice = selectedChoice else { return }
        finishRound(playerChoice: choice)
    }

    /// Leaving during the tie-breaker counts as a loss (the view asks to confirm first).
    func forfeit() {
        timerTask?.cancel()
        let winner = TieBreakerSide.opponent
        outcome = TieBreakerOutcome(winner: winner, decidedBy: "You left the tie-breaker.", rounds: rounds)
        recordMatch(won: false, tieBreakerWon: false)
        phase = .finished
    }

    private func startNextRound() {
        guard roundNumber < questions.count else { return }
        currentQuestion = questions[roundNumber]
        roundNumber += 1
        selectedChoice = nil
        opponentHasAnswered = false
        remaining = timeLimit
        roundStart = Date()
        if let question = currentQuestion {
            opponentAnswer = service.opponentAnswer(to: question)
        }
        phase = .question
        startTimer()
    }

    private func startTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, self.phase == .question else { return }
                let elapsed = Date().timeIntervalSince(self.roundStart)
                self.remaining = max(0, self.timeLimit - elapsed)
                if let opponent = self.opponentAnswer, opponent.choice != nil, elapsed >= opponent.time {
                    self.opponentHasAnswered = true
                }
                if self.remaining <= 0 {
                    self.finishRound(playerChoice: nil)   // ran out of time
                    return
                }
            }
        }
    }

    private func finishRound(playerChoice: Int?) {
        timerTask?.cancel()
        guard let question = currentQuestion, let opponent = opponentAnswer else { return }

        let elapsed = min(Date().timeIntervalSince(roundStart), timeLimit)
        let player = RoundAnswer(choice: playerChoice, time: playerChoice == nil ? timeLimit : elapsed)
        let verdict = TieBreakerRules.judge(question: question, player: player,
                                            opponent: opponent, opponentName: match.opponentName)

        rounds.append(CompletedRound(number: roundNumber, question: question,
                                     player: player, opponent: opponent,
                                     verdict: verdict,
                                     firstRecorded: firstRecorded(player: player, opponent: opponent)))
        phase = .roundResult
    }

    /// Whose answer reached the server first. Locally: the lower time.
    /// With Firestore (Sprint 3) this comes from the order the server recorded the writes.
    private func firstRecorded(player: RoundAnswer, opponent: RoundAnswer) -> TieBreakerSide? {
        switch (player.choice, opponent.choice) {
        case (nil, nil): return nil
        case (nil, _):   return .opponent
        case (_, nil):   return .player
        default:         return player.time <= opponent.time ? .player : .opponent
        }
    }

    /// "Next round" or "See result" after a round.
    func continueAfterRound() {
        guard let last = lastRound else { return }

        if let winner = last.verdict.winner {
            finish(winner: winner, decidedBy: last.verdict.reason)
        } else if rounds.count >= maxRounds {
            let result = TieBreakerRules.fallback(rounds: rounds, opponentName: match.opponentName)
            finish(winner: result.winner, decidedBy: result.reason)
        } else {
            startNextRound()
        }
    }

    // MARK: - 03 · Result

    private func finish(winner: TieBreakerSide?, decidedBy: String) {
        outcome = TieBreakerOutcome(winner: winner, decidedBy: decidedBy, rounds: rounds)
        recordMatch(won: winner == .player, tieBreakerWon: winner == .player)
        phase = .finished
    }

    /// Adds the match to the shared history and works out which badges it unlocked.
    private func recordMatch(won: Bool, tieBreakerWon: Bool?) {
        // Integration: rehearsals (Testing-mode sample) don't touch the real history.
        guard !match.isRehearsal else { return }

        let before = Set(ProgressCalculator.achievements(from: store.matches)
            .filter { $0.isUnlocked }.map { $0.id })

        store.record(MatchRecord(id: UUID(),
                              date: Date(),
                              subject: match.subject,
                              mode: match.mode,
                              difficultyLevel: match.difficultyLevel,
                              questionsCorrect: match.questionsCorrect,
                              questionsTotal: match.questionsTotal,
                              won: won,
                              tieBreakerWon: tieBreakerWon))

        newlyUnlocked = ProgressCalculator.achievements(from: store.matches)
            .filter { $0.isUnlocked && !before.contains($0.id) }
    }

    /// The "Evidence" line on the badge sheet (Figma 14 · 03): why this result unlocked the badge.
    func evidence(for badge: Achievement) -> String {
        if badge.id == "clutch-finisher", let outcome {
            return "Won the tie-breaker against \(match.opponentName) in round \(rounds.count). \(outcome.decidedBy) Earned today."
        }
        let earlier = max(badge.target - 1, 0)
        if badge.target > 1 {
            return "\(earlier) earlier toward \(badge.detail.lowercased()), plus this match. Earned today."
        }
        return "\(badge.detail): reached with this match. Earned today."
    }

    func addToShowcase(_ achievement: Achievement) {
        showcaseMessage = ShowcaseStorage.pin(achievement.id)
            ? "Added to your badge showcase."
            : "Your showcase is full. Unpin a badge in Achievements to make room."
    }
}
