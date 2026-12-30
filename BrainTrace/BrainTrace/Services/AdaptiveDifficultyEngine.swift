//
//  AdaptiveDifficultyEngine.swift
//  BrainTrace
//
//  Feature 7 · Adaptive Difficulty (Ali Hubail) – the skill rating.
//
//  Each subject has a skill score from 0 to 100. The score picks the level:
//      0–25 Easy · 25–50 Medium · 50–75 Hard · 75–100 Expert
//  always kept inside the player's own limits (starting level and challenge ceiling).
//
//  Before each answer the engine predicts the chance of getting the question right
//  from the gap between the player's skill and the question's level (the Elo idea
//  used to rate chess players). After the answer the score moves by how much the
//  result beat or missed that prediction:
//      • right on a question you were expected to miss → big jump up
//      • right on an easy one → small step up
//      • wrong on an easy one → big drop;  wrong on a hard one → small drop
//  Extra signals: a quick right answer counts a little more, a right answer after
//  hints counts less, and new players move fast before settling down.
//
//  Plain maths only, no AI. Scores are saved per account in LearningStore.
//

import Foundation
import Combine

enum LevelChange: Equatable {
    case up(Difficulty)
    case down(Difficulty)
}

final class AdaptiveDifficultyEngine: ObservableObject {
    @Published private(set) var subject: QuizSubject
    @Published private(set) var rating: Double
    @Published private(set) var current: Difficulty
    @Published private(set) var lastChange: LevelChange?
    /// How much the last answer moved the score (for "+9 skill").
    @Published private(set) var lastDelta: Double = 0
    @Published private(set) var answersCounted = 0

    let floor: Difficulty
    let ceiling: Difficulty          // the player's challenge limit
    private let store: LearningStore?

    init(start: Difficulty = .easy,
         floor: Difficulty = .easy,
         ceiling: Difficulty = .expert,
         subject: QuizSubject = .logic,
         store: LearningStore? = nil) {
        let ceiling = max(floor, ceiling)
        self.floor = floor
        self.ceiling = ceiling
        self.store = store
        self.subject = subject
        let saved = store?.skill(for: subject)
        let startRating = saved?.rating ?? Self.midpoint(of: min(max(start, floor), ceiling))
        let rating = Self.clamp(startRating, floor: floor, ceiling: ceiling)
        self.rating = rating
        self.answersCounted = saved?.answers ?? 0
        self.current = Self.level(for: rating, floor: floor, ceiling: ceiling)
    }

    /// Switches to another subject's saved skill (a new subject starts at the starting level).
    func select(_ subject: QuizSubject) {
        guard subject != self.subject else { return }
        self.subject = subject
        let saved = store?.skill(for: subject)
        rating = Self.clamp(saved?.rating ?? Self.midpoint(of: floor), floor: floor, ceiling: ceiling)
        answersCounted = saved?.answers ?? 0
        current = Self.level(for: rating, floor: floor, ceiling: ceiling)
        lastChange = nil
        lastDelta = 0
    }

    /// The chance (0–1) the player gets a question at `level` right, right now.
    func chance(at level: Difficulty) -> Double {
        Self.expectedChance(rating: rating, level: level)
    }

    /// Records one practice answer and moves the skill score.
    /// - Parameters:
    ///   - level: the level of the question that was answered
    ///   - seconds: time taken to answer (practice has no timer)
    ///   - hintsUsed: hints opened for this question (0, 1 or 2)
    func record(correct: Bool, level: Difficulty? = nil, seconds: Double? = nil, hintsUsed: Int = 0) {
        let before = current
        let delta = Self.change(rating: rating, level: level ?? current, correct: correct,
                                seconds: seconds, hintsUsed: hintsUsed, answers: answersCounted)
        let newRating = Self.clamp(rating + delta, floor: floor, ceiling: ceiling)
        lastDelta = newRating - rating
        rating = newRating
        answersCounted += 1
        current = Self.level(for: rating, floor: floor, ceiling: ceiling)
        if current > before {
            lastChange = .up(current)
        } else if current < before {
            lastChange = .down(current)
        } else {
            lastChange = nil
        }
        store?.setSkill(SubjectSkill(rating: rating, answers: answersCounted), for: subject)
    }

    // MARK: - The maths (pure, so it can be checked on its own)

    /// The width of each level band on the 0–100 scale.
    static let bandWidth = 25.0
    /// How sharply the predicted chance changes with the skill gap.
    static let spread = 12.0
    /// A right answer this fast (seconds) counts a little extra.
    static let quickAnswer = 10.0

    /// A question's own rating: the middle of its level's band (Easy 12.5 … Expert 87.5).
    static func midpoint(of level: Difficulty) -> Double {
        Double(level.rawValue - 1) * bandWidth + bandWidth / 2
    }

    /// The level for a score, kept inside the player's limits.
    static func level(for rating: Double, floor: Difficulty, ceiling: Difficulty) -> Difficulty {
        let raw = min(4, max(1, Int(rating / bandWidth) + 1))
        let level = Difficulty(rawValue: raw) ?? .easy
        return min(max(level, floor), ceiling)
    }

    /// Keeps a score between the bottom of the starting level and the top of the ceiling.
    static func clamp(_ rating: Double, floor: Difficulty, ceiling: Difficulty) -> Double {
        let low = Double(floor.rawValue - 1) * bandWidth
        let high = Double(ceiling.rawValue) * bandWidth
        return min(max(rating, low), high)
    }

    /// Predicted chance of a right answer: 50% when skill matches the question,
    /// higher when the player is stronger, lower when the question is harder.
    static func expectedChance(rating: Double, level: Difficulty) -> Double {
        1 / (1 + exp((midpoint(of: level) - rating) / spread))
    }

    /// How far the score moves per answer: about 18 for a brand-new player,
    /// settling towards 6 as answers build up.
    static func stepSize(answers: Int) -> Double {
        6 + 12 * exp(-Double(answers) / 15)
    }

    /// The change in score for one answer.
    static func change(rating: Double, level: Difficulty, correct: Bool,
                       seconds: Double?, hintsUsed: Int, answers: Int) -> Double {
        // A right answer after hints is only partly the player's own.
        let result: Double
        if correct {
            result = hintsUsed == 0 ? 1 : (hintsUsed == 1 ? 0.75 : 0.6)
        } else {
            result = 0
        }
        var step = stepSize(answers: answers)
        if correct, hintsUsed == 0, let seconds, seconds < quickAnswer {
            step *= 1.15                     // quick and sure
        }
        return step * (result - expectedChance(rating: rating, level: level))
    }
}
