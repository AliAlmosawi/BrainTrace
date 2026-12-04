import Foundation

enum QuestionBank {
    static let all: [Question] = [
        Question(text: "What is the capital of Bahrain?",
                 options: ["Muharraq", "Manama", "Riffa", "Isa Town"],
                 correctIndex: 1,
                 explanation: "Manama is the capital and largest city of Bahrain.",
                 hint: "It is on the northern coast.",
                 difficulty: .easy),
        Question(text: "HTTP status 404 means?",
                 options: ["Server error", "Not found", "OK", "Forbidden"],
                 correctIndex: 1,
                 explanation: "404 means the server could not find the requested page.",
                 hint: "The page you asked for is missing.",
                 difficulty: .easy),
        Question(text: "2 + 2 × 3 = ?",
                 options: ["8", "12", "10", "6"],
                 correctIndex: 0,
                 explanation: "Multiplication comes first: 2 × 3 = 6, then 2 + 6 = 8.",
                 hint: "Multiplication comes before addition.",
                 difficulty: .medium),
        Question(text: "Which data structure is LIFO?",
                 options: ["Queue", "Stack", "Array", "Tree"],
                 correctIndex: 1,
                 explanation: "A stack removes the most recently added item first (Last In, First Out).",
                 hint: "Think of a pile of plates.",
                 difficulty: .medium),
        Question(text: "Binary search time complexity?",
                 options: ["O(n)", "O(1)", "O(log n)", "O(n²)"],
                 correctIndex: 2,
                 explanation: "Each step halves the remaining data, which gives O(log n).",
                 hint: "You halve the search space each step.",
                 difficulty: .hard),
        Question(text: "Average lookup in a Swift Dictionary?",
                 options: ["O(n)", "O(1)", "O(log n)", "O(n log n)"],
                 correctIndex: 1,
                 explanation: "Dictionaries use hashing, so a lookup is O(1) on average.",
                 hint: "It uses hashing.",
                 difficulty: .hard)
    ]

    static func next(for level: Difficulty, excluding used: Set<UUID> = []) -> Question {
        let unused = all.filter { !used.contains($0.id) }
        let atLevel = unused.filter { $0.difficulty == level }
        return atLevel.randomElement() ?? unused.randomElement() ?? all.randomElement()!
    }}
