import Foundation

enum Difficulty: Int, Comparable, Codable {
    case easy = 1, medium, hard, expert

    static func < (a: Difficulty, b: Difficulty) -> Bool {
        a.rawValue < b.rawValue
    }

    var title: String {
        switch self {
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .hard: return "Hard"
        case .expert: return "Expert"
        }
    }
}

struct Question: Identifiable, Codable {
    var id = UUID()
    let text: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
    let hint: String
    let difficulty: Difficulty
}
