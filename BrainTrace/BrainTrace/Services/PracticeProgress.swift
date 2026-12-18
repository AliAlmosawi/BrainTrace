import Foundation
import Combine

struct MissedQuestion: Identifiable {
    let id = UUID()
    let question: Question
    let chosenIndex: Int
    let number: Int              // 1-based position in the match
}

struct MatchResult: Identifiable {
    let id = UUID()
    let correct: Int
    let total: Int
    let level: Difficulty
    let guided: Bool
}

final class PracticeProgress: ObservableObject {
    static let lossesBeforeRecommendation = 2

    @Published private(set) var lossStreak = 0
    @Published private(set) var results: [MatchResult] = []
    @Published private(set) var missed: [MissedQuestion] = []

    var shouldRecommend: Bool { lossStreak >= Self.lossesBeforeRecommendation }
    var lastResult: MatchResult? { results.last }

    func startMatch() {
        missed = []
    }

    func addMissed(_ question: Question, chosen: Int, number: Int) {
        missed.append(MissedQuestion(question: question, chosenIndex: chosen, number: number))
    }

    func recordMatch(correct: Int, total: Int, level: Difficulty, guided: Bool) {
        results.append(MatchResult(correct: correct, total: total, level: level, guided: guided))
        if results.count > 5 { results.removeFirst() }

        let tough = Double(correct) / Double(max(total, 1)) < 0.6
        if !tough {
            lossStreak = 0
        } else if !guided {
            lossStreak += 1      // a tough guided match does not count
        }
    }
}
