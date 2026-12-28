import Foundation
import Combine

struct MissedQuestion: Identifiable, Codable {
    var id = UUID()
    let question: Question
    let chosenIndex: Int
    let number: Int              // 1-based position in the match
}

struct MatchResult: Identifiable, Codable {
    var id = UUID()
    let correct: Int
    let total: Int
    let level: Difficulty
    let guided: Bool
}

final class PracticeProgress: ObservableObject {
    static let lossesBeforeRecommendation = 2

    @Published private(set) var lossStreak = 0 { didSet { save() } }
    @Published private(set) var results: [MatchResult] = [] { didSet { save() } }
    @Published private(set) var missed: [MissedQuestion] = [] { didSet { save() } }

    // Integration: kept on the phone per account, so the Coach still knows your last
    // rounds after the practice screen closes.
    private struct Saved: Codable {
        var lossStreak: Int
        var results: [MatchResult]
        var missed: [MissedQuestion]
    }

    private let storageKey: String?
    private var isLoading = false

    init(userID: String? = PlayerStore.shared.userID) {
        storageKey = userID.map { "braintrace.practice." + $0 }
        guard let storageKey, let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        isLoading = true
        lossStreak = saved.lossStreak
        results = saved.results
        missed = saved.missed
        isLoading = false
    }

    private func save() {
        guard !isLoading, let storageKey,
              let data = try? JSONEncoder().encode(Saved(lossStreak: lossStreak, results: results, missed: missed))
        else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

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
