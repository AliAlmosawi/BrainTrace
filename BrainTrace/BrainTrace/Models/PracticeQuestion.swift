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

    /// The name of a stored level number (1–4), so players and admins never see the number.
    static func title(for level: Int) -> String {
        (Difficulty(rawValue: level) ?? .medium).title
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

    // Optional extras for richer feedback (a generated question can leave them out)
    var secondHint: String? = nil
    var skill: String? = nil
    var trapTitle: String? = nil
    var trapText: String? = nil
    var whyNot: [String]? = nil      // one note per option, empty for the correct one
}
