//
//  AnswerChecker.swift
//  BrainTrace
//
//  A second opinion on AI questions (Features 6 and 13). The AI sometimes marks a wrong
//  answer, or writes a question with no right answer at all. So before anyone sees a new
//  question, the AI is asked to answer it again without being told which answer was marked.
//  If the two don't agree, the question is dropped.
//

import Foundation
import FirebaseAILogic

enum AnswerChecker {
    struct Item {
        var text: String
        /// The choices, in the order they were written. Empty for fill in the blank.
        var options: [String]
        /// Positions of the answers marked as right.
        var marked: Set<Int> = []
        /// Put in order: `options` are in the right order, so they're shuffled before asking.
        var isOrdering = false
        /// Fill in the blank: the answers that are accepted.
        var accepted: [String] = []
    }

    private struct Response: Decodable { let answers: [Answer] }
    private struct Answer: Decodable {
        let question: Int
        let picks: [Int]?
        let blankIsRight: Bool?
    }

    private static let timeLimit: TimeInterval = 25

    private static var model: GenerativeModel {
        let answer = Schema.object(properties: [
            "question": .integer(description: "The question's number"),
            "picks": .array(items: .integer(), description: """
                The numbers of your answers. PICK ONE: one number. PICK ALL: every right one. ORDER: every item's \
                number, in the right order. An empty list if no option is right or the question can't be answered.
                """),
            "blankIsRight": .boolean(description: "BLANK only: true if the given answer correctly fills the blank. Every other type: false")
        ])
        let schema = Schema.object(properties: ["answers": .array(items: answer)])
        return FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: QuestionGenerator.modelName,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: schema))
    }

    /// One result per question: true = same answer, false = a different one, nil = not answered.
    /// Returns nil when the AI couldn't be asked; the questions are then kept as they are.
    static func check(_ items: [Item]) async -> [Bool?]? {
        guard !items.isEmpty else { return [] }
        // The order each question's options are shown in, as positions in `options`.
        let shown = items.map { $0.isOrdering ? Array($0.options.indices).shuffled() : Array($0.options.indices) }
        let text = prompt(items, shown: shown)
        do {
            let response = try await TournamentAI.withTimeout(timeLimit) { try await model.generateContent(text) }
            guard let data = response.text?.data(using: .utf8) else { return nil }
            let answers = try JSONDecoder().decode(Response.self, from: data).answers
            let byNumber = Dictionary(answers.map { ($0.question, $0) }, uniquingKeysWith: { first, _ in first })
            return items.indices.map { i in
                let result = byNumber[i + 1].flatMap {
                    agrees(items[i], shown: shown[i], picks: $0.picks, blankIsRight: $0.blankIsRight)
                }
                #if DEBUG
                if result != true {
                    let given = byNumber[i + 1].map { "\($0.picks ?? []) blank \($0.blankIsRight.map(String.init) ?? "-")" } ?? "no answer"
                    print("Answer check \(result == false ? "dropped" : "unsure"): \(items[i].text) | shown \(shown[i].map { items[i].options[$0] }) | marked \(items[i].marked.map { $0 + 1 }.sorted()) \(items[i].accepted) | second answer \(given)")
                }
                #endif
                return result
            }
        } catch {
            print("Answer check skipped: \("\(error)".prefix(200))")
            return nil
        }
    }

    /// Whether the AI's second answer matches the marked one. `picks` count from 1, as shown.
    static func agrees(_ item: Item, shown: [Int], picks: [Int]?, blankIsRight: Bool?) -> Bool? {
        if item.options.isEmpty { return blankIsRight }
        guard let picks else { return nil }
        let positions = picks.compactMap { shown.indices.contains($0 - 1) ? shown[$0 - 1] : nil }
        guard positions.count == picks.count else { return nil }      // a number that isn't there
        return item.isOrdering ? positions == Array(item.options.indices) : Set(positions) == item.marked
    }

    private static func prompt(_ items: [Item], shown: [[Int]]) -> String {
        let questions = items.enumerated().map { index, item in
            let kind = item.options.isEmpty ? "BLANK" : item.isOrdering ? "ORDER"
                : item.marked.count > 1 ? "PICK ALL" : "PICK ONE"
            var lines = ["Question \(index + 1) (\(kind)): \(item.text)"]
            if item.options.isEmpty {
                lines.append("Given answer: \(item.accepted.joined(separator: " / "))")
            }
            lines += shown[index].enumerated().map { "\($0.offset + 1). \(item.options[$0.element])" }
            return lines.joined(separator: "\n")
        }
        return """
        You check quiz questions before students play them. Work out the answer to every question yourself, \
        carefully, using only facts you are sure of. Do any calculation or number pattern step by step.
        If none of the options is right, give an empty list of picks. Never pick the closest one.

        \(questions.joined(separator: "\n\n"))
        """
    }
}
