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
//  Integration: in a quiz room (#3) the opponent is the real other player.
//  Their choice and answers arrive through the room (`receiveOpponent`), and this
//  phone waits for them instead of simulating an answer.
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
    /// Room only: you have made your move and the other player hasn't yet.
    @Published private(set) var isWaitingForOpponent = false
    /// Room only: why the tie-breaker ended without you choosing it, e.g. "Maya chose to keep the tie."
    @Published private(set) var notice: String?

    let match: TiedMatch

    private let service: TieBreakerServiceProtocol
    private let store: PlayerStore
    private var questions: [TieBreakerQuestion] = []
    private var opponentAnswer: RoundAnswer?
    private var roundStart = Date()
    private var timerTask: Task<Void, Never>?

    // Room only (real opponent)
    private var myVote: TieBreakerRoomLink.Vote?
    private var myAnswers: [RoundAnswer] = []
    private var opponentVote: TieBreakerRoomLink.Vote?
    private var opponentAnswers: [RoundAnswer] = []
    private var offerWaitTask: Task<Void, Never>?
    /// How long to wait for the other player before going on without them
    /// (for example if they closed the app).
    private let offerGrace: TimeInterval = 60
    /// After you answer, how long the other player may stay silent before they count as gone.
    /// Their own phone always sends an answer (or a timeout) within the time limit plus the
    /// automatic move to the next round, so only a closed app or lost connection gets this far.
    private let silenceLimit: TimeInterval = 60
    /// Room only: round results move on by themselves, so both phones stay in step.
    static let autoContinueDelay: TimeInterval = 8
    private var autoContinueTask: Task<Void, Never>?
    @Published private(set) var autoContinueDeadline: Date?
    private var answeredAt: Date?

    private var room: TieBreakerRoomLink? { match.room }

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

    /// Room only: has the other player chosen yet? Shown on the Extra Chance offer.
    var opponentStatusText: String? {
        guard room != nil else { return nil }
        switch opponentVote {
        case .accept:       return "\(match.opponentName) is ready"
        case .keep, .left:  return "\(match.opponentName) chose to keep the tie"
        case nil:           return "Waiting for \(match.opponentName) to choose…"
        }
    }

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

    func acceptExtraChance() {
        guard phase == .offer else { return }
        guard let room else {
            questions = service.questions(for: match.subject)
            startNextRound()
            return
        }
        guard myVote == nil else { return }
        // Same questions in the same order on both phones.
        questions = TieBreakerService().questions(for: match.subject, seed: room.code)
        myVote = .accept
        isWaitingForOpponent = true
        Task { await room.sendVote(.accept) }
        startOfferWait()
        evaluateRoom()
    }

    /// "Keep the tie · Finish": the shared place stands, by the player's choice.
    func keepTie() {
        guard phase == .offer else { return }
        if let room, myVote != .keep {      // also if you said ready, then changed your mind
            myVote = .keep
            Task { await room.sendVote(.keep) }
        }
        endWithKeptTie()
    }

    private func endWithKeptTie() {
        offerWaitTask?.cancel()
        isWaitingForOpponent = false
        // Shared first place counts as a win (the same rule as a tie in a quiz room).
        recordMatch(won: true, tieBreakerWon: nil, sharedFirst: true)
        phase = .keptTie
    }

    /// Room only: the room asks the player to leave (e.g. "Done" on the room results).
    /// Before the rounds this keeps the tie; during them it counts as leaving.
    func leaveIfUnfinished() {
        switch phase {
        case .offer:                 keepTie()
        case .question, .roundResult: forfeit()
        case .finished, .keptTie:    break
        }
    }

    /// Room only: you opened the room again after closing the app during this tie-breaker.
    /// It can't be played a second time, so your earlier choice decides.
    func resume(previousVote: TieBreakerRoomLink.Vote, opponentVote: TieBreakerRoomLink.Vote?) {
        guard phase == .offer else { return }
        self.opponentVote = opponentVote
        myVote = previousVote
        switch (previousVote, opponentVote) {
        case (.accept, .left):
            finish(winner: .player, decidedBy: "\(match.opponentName) left the tie-breaker.")
        case (.left, _), (.accept, .accept):      // the rounds had started without you
            if previousVote != .left, let room {
                myVote = .left
                Task { await room.sendVote(.left) }
            }
            finish(winner: .opponent, decidedBy: "You left the tie-breaker.")
        default:
            keepTie()
        }
    }

    // MARK: - 02 · Sudden death

    func lockInAnswer() {
        guard phase == .question, let choice = selectedChoice else { return }
        finishRound(playerChoice: choice)
    }

    /// Leaving during the tie-breaker counts as a loss (the view asks to confirm first).
    func forfeit() {
        guard phase == .question || phase == .roundResult else { return }
        timerTask?.cancel()
        isWaitingForOpponent = false
        if let room {
            myVote = .left
            Task { await room.sendVote(.left) }
        }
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
        isWaitingForOpponent = false
        if room != nil {
            opponentAnswer = nil      // arrives from the other phone
        } else if let question = currentQuestion {
            opponentAnswer = service.opponentAnswer(to: question)
        }
        phase = .question
        startTimer()
        evaluateRoom()                // they may have answered this round already
    }

    private func startTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, self.phase == .question else { return }
                let elapsed = Date().timeIntervalSince(self.roundStart)
                self.remaining = max(0, self.timeLimit - elapsed)
                if self.room != nil {
                    // Real opponent: if they never answer (e.g. they closed the app), count it as a timeout.
                    if self.isWaitingForOpponent, let answeredAt = self.answeredAt,
                       Date().timeIntervalSince(answeredAt) >= self.silenceLimit {
                        self.opponentStoppedResponding()
                        return
                    }
                    if self.isWaitingForOpponent { continue }   // you have answered: just wait
                } else if let opponent = self.opponentAnswer, opponent.choice != nil, elapsed >= opponent.time {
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
        guard !isWaitingForOpponent else { return }
        let elapsed = min(Date().timeIntervalSince(roundStart), timeLimit)
        let player = RoundAnswer(choice: playerChoice, time: playerChoice == nil ? timeLimit : elapsed)

        if let room {
            // Send your answer, then wait for the other player's (the timer keeps running for the grace period).
            myAnswers.append(player)
            isWaitingForOpponent = true
            answeredAt = Date()
            let answers = myAnswers
            Task { await room.sendAnswers(answers) }
            evaluateRoom()
            return
        }

        timerTask?.cancel()
        guard let opponent = opponentAnswer else { return }
        completeRound(player: player, opponent: opponent)
    }

    private func completeRound(player: RoundAnswer, opponent: RoundAnswer) {
        timerTask?.cancel()
        isWaitingForOpponent = false
        guard let question = currentQuestion else { return }
        GameEffects.answer(correct: player.isCorrect(for: question))   // A6
        let verdict = TieBreakerRules.judge(question: question, player: player,
                                            opponent: opponent, opponentName: match.opponentName,
                                            isLastRound: rounds.count + 1 >= maxRounds)

        rounds.append(CompletedRound(number: roundNumber, question: question,
                                     player: player, opponent: opponent,
                                     verdict: verdict,
                                     firstRecorded: firstRecorded(player: player, opponent: opponent)))
        phase = .roundResult
        if room != nil { scheduleAutoContinue() }
    }

    /// Room only: both players move on after a few seconds, even if one doesn't tap.
    private func scheduleAutoContinue() {
        autoContinueTask?.cancel()
        let roundCount = rounds.count
        autoContinueDeadline = Date().addingTimeInterval(Self.autoContinueDelay)
        autoContinueTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.autoContinueDelay))
            guard let self, !Task.isCancelled, self.phase == .roundResult,
                  self.rounds.count == roundCount else { return }
            self.continueAfterRound()
        }
    }

    /// Whose correct answer counts as recorded first: the lower time.
    /// In a room an exact tie is settled the same way on both phones (TieBreakerRoomLink).
    private func firstRecorded(player: RoundAnswer, opponent: RoundAnswer) -> TieBreakerSide? {
        switch (player.choice, opponent.choice) {
        case (nil, nil): return nil
        case (nil, _):   return .opponent
        case (_, nil):   return .player
        default:
            if player.time == opponent.time, let room {
                return room.playerWinsExactTies ? .player : .opponent
            }
            return player.time <= opponent.time ? .player : .opponent
        }
    }

    // MARK: - Room: the real opponent

    /// Called whenever the other player's entry in the room changes.
    func receiveOpponent(vote: TieBreakerRoomLink.Vote?, answers: [RoundAnswer]) {
        guard room != nil else { return }
        opponentVote = vote
        opponentAnswers = answers
        evaluateRoom()
    }

    /// Moves the tie-breaker on once both players have made their move.
    private func evaluateRoom() {
        guard room != nil else { return }
        switch phase {
        case .offer:
            if opponentVote == .keep || opponentVote == .left {
                notice = "\(match.opponentName) chose to keep the tie."
                endWithKeptTie()
            } else if opponentVote == .accept && myVote == .accept {
                offerWaitTask?.cancel()
                isWaitingForOpponent = false
                startNextRound()
            }
        case .question, .roundResult:
            // They left, or backed out after saying ready: you take the win.
            if opponentVote == .left || opponentVote == .keep {
                timerTask?.cancel()
                isWaitingForOpponent = false
                finish(winner: .player, decidedBy: "\(match.opponentName) left the tie-breaker.")
                return
            }
            guard phase == .question else { return }
            opponentHasAnswered = opponentAnswers.count >= roundNumber
            if isWaitingForOpponent, opponentAnswers.count >= roundNumber,
               let mine = myAnswers.last {
                completeRound(player: mine, opponent: opponentAnswers[roundNumber - 1])
            }
        case .finished, .keptTie:
            break
        }
    }

    /// Their answer never arrived (app closed or connection lost): they count as having left.
    /// Guessing a timeout here could make the two phones disagree if the answer arrives late.
    private func opponentStoppedResponding() {
        isWaitingForOpponent = false
        finish(winner: .player, decidedBy: "\(match.opponentName) stopped responding.")
    }

    /// If the other player never chooses on the offer, the tie stands.
    private func startOfferWait() {
        offerWaitTask?.cancel()
        offerWaitTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(self?.offerGrace ?? 60))
            guard let self, !Task.isCancelled, self.phase == .offer else { return }
            self.notice = "\(self.match.opponentName) didn't respond, so the tie stands."
            // Tell the other phone too, so it can't start the rounds on its own later.
            if let room = self.room {
                self.myVote = .keep
                Task { await room.sendVote(.keep) }
            }
            self.endWithKeptTie()
        }
    }

    /// "Next round" or "See result" after a round.
    func continueAfterRound() {
        guard phase == .roundResult, let last = lastRound else { return }
        autoContinueTask?.cancel()
        autoContinueDeadline = nil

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
        guard outcome == nil else { return }
        outcome = TieBreakerOutcome(winner: winner, decidedBy: decidedBy, rounds: rounds)
        if let winner {
            recordMatch(won: winner == .player, tieBreakerWon: winner == .player)
        } else {
            // Still level after every round: the shared first place stands, as if the tie was kept.
            recordMatch(won: true, tieBreakerWon: nil, sharedFirst: true)
        }
        if winner == .player { GameEffects.celebrate() }   // A6
        phase = .finished
    }

    /// Adds the match to the shared history and works out which badges it unlocked.
    private func recordMatch(won: Bool, tieBreakerWon: Bool?, sharedFirst: Bool? = nil) {
        // Integration: rehearsals (the preview sample) don't touch the real history.
        guard !match.isRehearsal else { return }

        let before = Set(ProgressCalculator.achievements(from: store.matches)
            .filter { $0.isUnlocked }.map { $0.id })

        store.record(MatchRecord(id: room?.matchID ?? UUID(),
                              date: Date(),
                              subject: match.subject,
                              mode: match.mode,
                              difficultyLevel: match.difficultyLevel,
                              questionsCorrect: match.questionsCorrect,
                              questionsTotal: match.questionsTotal,
                              won: won,
                              tieBreakerWon: tieBreakerWon,
                              sharedFirst: sharedFirst),
                     announcesBadges: false)      // this screen shows its own badge sheet

        newlyUnlocked = ProgressCalculator.achievements(from: store.matches)
            .filter { $0.isUnlocked && !before.contains($0.id) }

        room?.onSaved(tieBreakerWon.map { $0 ? .player : .opponent })
    }

    /// How this match earned the badge, shown on the badge sheet.
    func evidence(for badge: Achievement) -> String {
        if badge.id == "clutch-finisher", let outcome {
            // No round was finished, e.g. the opponent left straight away.
            guard !rounds.isEmpty else { return "Won the tie-breaker against \(match.opponentName). Earned today." }
            return "Won the tie-breaker against \(match.opponentName) in round \(rounds.count). \(outcome.decidedBy) Earned today."
        }
        if badge.id == "history-buff" {
            // The target is a score, not a number of matches: "Reached 60 mastery in History with this match."
            let what = badge.detail.replacingOccurrences(of: "Reach \(badge.target) ", with: "")
            return "Reached \(badge.target) \(what) with this match. Earned today."
        }
        if badge.target > 1 {
            return "\(badge.target - 1) earlier toward \(badge.detail.lowercased()), plus this match. Earned today."
        }
        return "\(badge.detail): reached with this match. Earned today."
    }

    func addToShowcase(_ achievement: Achievement) {
        showcaseMessage = ShowcaseStorage.pin(achievement.id)
            ? "Added to your badge showcase."
            : "Your showcase is full. Unpin a badge in Achievements to make room."
    }
}
