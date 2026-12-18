import Foundation
import Combine
final class AdaptiveDifficultyEngine: ObservableObject {
    @Published private(set) var current: Difficulty
    let floor: Difficulty
    let ceiling: Difficulty          // the player's challenge limit
    private var correctStreak = 0
    private var wrongStreak = 0

    init(start: Difficulty = .medium,
         floor: Difficulty = .easy,
         ceiling: Difficulty = .hard) {
        self.floor = floor
        self.ceiling = ceiling
        self.current = min(max(start, floor), ceiling)
    }

    func record(correct: Bool) {
        if correct {
            correctStreak += 1
            wrongStreak = 0
            if correctStreak >= 2,
               let up = Difficulty(rawValue: current.rawValue + 1),
               up <= ceiling {
                current = up
                correctStreak = 0
            }
        } else {
            wrongStreak += 1
            correctStreak = 0
            if wrongStreak >= 2,
               let down = Difficulty(rawValue: current.rawValue - 1),
               down >= floor {
                current = down
                wrongStreak = 0
            }
        }
    }
}
