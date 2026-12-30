import Foundation
import Combine

enum LevelChange: Equatable {
    case up(Difficulty)
    case down(Difficulty)
}

final class AdaptiveDifficultyEngine: ObservableObject {
    @Published private(set) var current: Difficulty
    @Published private(set) var correctStreak = 0
    @Published private(set) var wrongStreak = 0
    @Published private(set) var lastChange: LevelChange?

    let floor: Difficulty
    let ceiling: Difficulty          // the player's challenge limit
    let streakNeeded = 2

    init(start: Difficulty = .medium,
         floor: Difficulty = .easy,
         ceiling: Difficulty = .hard) {
        self.floor = floor
        self.ceiling = ceiling
        self.current = min(max(start, floor), ceiling)
    }

    func record(correct: Bool) {
        lastChange = nil
        if correct {
            correctStreak += 1
            wrongStreak = 0
            if correctStreak >= streakNeeded,
               let up = Difficulty(rawValue: current.rawValue + 1),
               up <= ceiling {
                current = up
                lastChange = .up(up)
                correctStreak = 0
            }
        } else {
            wrongStreak += 1
            correctStreak = 0
            if wrongStreak >= streakNeeded,
               let down = Difficulty(rawValue: current.rawValue - 1),
               down >= floor {
                current = down
                lastChange = .down(down)
                wrongStreak = 0
            }
        }
    }
}
