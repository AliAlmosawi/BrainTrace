import Foundation

enum BotPlayer {
    static func answersCorrectly(at level: Difficulty) -> Bool {
        let chance: Double
        switch level {
        case .easy: chance = 0.9
        case .medium: chance = 0.75
        case .hard: chance = 0.6
        case .expert: chance = 0.45
        }
        return Double.random(in: 0..<1) < chance
    }
}
