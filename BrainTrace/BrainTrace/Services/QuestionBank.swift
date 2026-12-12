import Foundation

enum QuestionBank {
    static let all: [Question] = [
        // MARK: Easy
        Question(text: "What is the capital of Bahrain?",
                 options: ["Muharraq", "Manama", "Riffa", "Isa Town"],
                 correctIndex: 1,
                 explanation: "Manama is the capital and largest city of Bahrain.",
                 hint: "It is on the northern coast.",
                 difficulty: .easy),
        Question(text: "Which planet is known as the Red Planet?",
                 options: ["Venus", "Mars", "Jupiter", "Mercury"],
                 correctIndex: 1,
                 explanation: "Iron oxide (rust) on its surface gives Mars a reddish color.",
                 hint: "It is named after the Roman god of war.",
                 difficulty: .easy),
        Question(text: "What is the largest ocean on Earth?",
                 options: ["Atlantic Ocean", "Indian Ocean", "Pacific Ocean", "Arctic Ocean"],
                 correctIndex: 2,
                 explanation: "The Pacific Ocean is the largest and deepest ocean on Earth.",
                 hint: "It is bigger than all the land on Earth put together.",
                 difficulty: .easy),

        // MARK: Medium
        Question(text: "2 + 2 × 3 = ?",
                 options: ["8", "12", "10", "6"],
                 correctIndex: 0,
                 explanation: "Multiplication comes first: 2 × 3 = 6, then 2 + 6 = 8.",
                 hint: "Multiplication comes before addition.",
                 difficulty: .medium),
        Question(text: "What is the chemical symbol for gold?",
                 options: ["Go", "Gd", "Au", "Ag"],
                 correctIndex: 2,
                 explanation: "Au comes from the Latin word aurum. Ag is silver.",
                 hint: "It comes from the Latin word \"aurum\".",
                 difficulty: .medium),
        Question(text: "What is the capital of Australia?",
                 options: ["Sydney", "Melbourne", "Canberra", "Perth"],
                 correctIndex: 2,
                 explanation: "Canberra was chosen as a compromise between Sydney and Melbourne.",
                 hint: "It is not the biggest city. It was built as a compromise.",
                 difficulty: .medium),
        Question(text: "What is 15% of 200?",
                 options: ["20", "25", "30", "35"],
                 correctIndex: 2,
                 explanation: "10% of 200 is 20 and 5% is 10, so 15% is 30.",
                 hint: "10% of 200 is 20. Add half of that.",
                 difficulty: .medium),

        // MARK: Hard
        Question(text: "Which element has the atomic number 26?",
                 options: ["Iron", "Copper", "Zinc", "Nickel"],
                 correctIndex: 0,
                 explanation: "Iron (Fe) has 26 protons, so its atomic number is 26.",
                 hint: "It is the main metal in steel.",
                 difficulty: .hard),
        Question(text: "How many bones are in an adult human body?",
                 options: ["186", "206", "226", "256"],
                 correctIndex: 1,
                 explanation: "Adults have 206 bones. Babies are born with around 300 that fuse over time.",
                 hint: "It is a little more than 200.",
                 difficulty: .hard)
    ]

    static func next(for level: Difficulty, excluding used: Set<UUID> = []) -> Question {
        let unused = all.filter { !used.contains($0.id) }
        let atLevel = unused.filter { $0.difficulty == level }
        return atLevel.randomElement() ?? unused.randomElement() ?? all.randomElement()!
    }
}
