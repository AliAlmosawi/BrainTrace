//
//  QuestionGenerator.swift
//  BrainTrace
//
//  Feature 6 · AI Question Generator (Huzaifa).
//  Adapted from team code and fitted to this project:
//    • Gemini (Firebase AI Logic) returns JSON that matches a schema.
//    • QualityFilter drops broken or weak questions before anyone sees them.
//    • Whatever passes is sent to the admin review queue (Feature 14) – never straight to players.
//  Levels use the app's 1–4 Difficulty scale (Easy, Medium, Hard, Expert).
//

import Foundation
import FirebaseCore
import FirebaseAILogic

// MARK: - Request and result

enum QuestionFormat: String, CaseIterable, Identifiable {
    case multipleChoice = "Multiple choice"
    case trueFalse = "True or false"
    var id: String { rawValue }
}

struct GenerationRequest {
    var topic: String
    var subject: QuizSubject = .logic
    var count: Int = 5
    /// One difficulty for the whole batch, 1 (Easy) to 4 (Expert).
    var level: Int = 1
    var format: QuestionFormat = .multipleChoice

    /// The level kept inside 1–4.
    var safeLevel: Int {
        min(max(level, 1), 4)
    }
}

/// One question that passed the quality check.
struct GeneratedQuestion: Identifiable {
    var id = UUID()
    var text: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
    var hints: [String]
    var whyOthers: [String]
    var level: Int

    var correctAnswer: String { options.indices.contains(correctIndex) ? options[correctIndex] : "" }

    var reviewQuestion: ReviewQuestion {
        ReviewQuestion(text: text, options: options, correctIndex: correctIndex, explanation: explanation)
    }
}

struct QualityReport {
    var kept: [GeneratedQuestion]
    var removedReasons: [String]
    var removedCount: Int { removedReasons.count }
}

enum GeneratorError: LocalizedError {
    case unavailable, empty, unreadable, noUsable(Int)

    var errorDescription: String? {
        switch self {
        case .unavailable: "The AI couldn't be reached. Try again in a moment."
        case .empty: "The AI didn't send anything back. Please try again."
        case .unreadable: "The AI's answer was in the wrong format. Please try again."
        case .noUsable(let removed):
            removed > 0
                ? "None of the questions passed the quality check (\(removed) removed). Try a more specific topic."
                : "The AI couldn't make questions for this topic. Try a clearer, study-related topic."
        }
    }
}

// MARK: - Topic check (before calling the AI)

enum TopicCheck: Equatable {
    case empty, tooShort, tooLong, isAQuestion, good

    init(_ topic: String) {
        let t = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { self = .empty }
        else if t.count < 3 { self = .tooShort }
        else if t.count > 60 { self = .tooLong }
        else if t.hasSuffix("?") { self = .isAQuestion }
        else { self = .good }
    }

    var message: String {
        switch self {
        case .empty: "Type a topic or pick one below."
        case .tooShort: "Add a few more letters so the AI knows what you mean."
        case .tooLong: "Keep it under 60 characters. Use a topic, not a paragraph."
        case .isAQuestion: "Use a topic, not a full question. For example: \"Photosynthesis\"."
        case .good: "Topic looks good"
        }
    }

    var isValid: Bool { self == .good }
}

// MARK: - Gemini

enum QuestionGenerator {
    static let modelName = "gemini-3.5-flash-lite"

    /// JSON shape Gemini must answer with.
    private struct Response: Decodable { let questions: [Item] }
    fileprivate struct Item: Decodable {
        let question: String
        let options: [String]
        let correctIndex: Int
        let explanation: String
        let hints: [String]
        let whyOthers: [String]?
        let difficulty: Int
    }

    private static var model: GenerativeModel {
        let item = Schema.object(properties: [
            "question": .string(description: "The question, one or two clear sentences"),
            "options": .array(items: .string(), description: "Answer options, exactly one correct"),
            "correctIndex": .integer(description: "0-based index of the correct option"),
            "explanation": .string(description: "1-2 sentences on why the correct answer is right"),
            "hints": .array(items: .string(), description: "2 hints that guide thinking without giving the answer"),
            "whyOthers": .array(items: .string(), description: "One short note per wrong option on why it is wrong"),
            "difficulty": .integer(description: "1 (easy) to 4 (expert)")
        ], optionalProperties: ["whyOthers"])
        let schema = Schema.object(properties: ["questions": .array(items: item)])
        // Gemini 3 models work best with their default temperature, so only the JSON format is set.
        return FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: modelName,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: schema))
    }

    /// Asks Gemini for questions, filters them, and tries once more if nothing usable came back.
    static func generate(_ request: GenerationRequest) async throws -> QualityReport {
        guard FirebaseApp.app() != nil else { return sample(request) }   // Xcode Previews

        var lastError = GeneratorError.empty
        for _ in 0..<2 {
            do {
                let response = try await model.generateContent(prompt(request))
                guard let text = response.text, !text.isEmpty else { throw GeneratorError.empty }
                let report = QualityFilter.filter(try decode(text).questions, request: request)
                if !report.kept.isEmpty { return report }
                lastError = .noUsable(report.removedCount)
            } catch let error as GeneratorError {
                lastError = error
            } catch {
                print("Question generator error: \(error)")
                lastError = .unavailable
            }
        }
        throw lastError
    }

    /// What each level means, in words the model can follow. Without this Gemini
    /// treats every level as "university hard".
    private static let levelGuide: [Int: String] = [
        1: "Level 1 (Easy): something most people know after one short lesson. One step, everyday words, a clearly wrong set of distractors. A 12-year-old who studied the topic for 10 minutes should get it right.",
        2: "Level 2 (Medium): basic school-level understanding. One or two steps, simple vocabulary, distractors a little closer to the answer.",
        3: "Level 3 (Hard): needs real understanding of the topic. Two or three steps or applying an idea to a new example. Distractors are common mistakes.",
        4: "Level 4 (Expert): for someone who has studied the topic well. Several steps, careful reading, or a subtle detail. Distractors are very believable."
    ]

    static func prompt(_ r: GenerationRequest) -> String {
        let formatRule = r.format == .trueFalse
            ? "Every question is a statement to judge. Options must be exactly [\"True\", \"False\"]."
            : "Give 4 answer options. Exactly one is correct."
        let guide = levelGuide[r.safeLevel] ?? ""
        return """
        You write quiz questions for Brain Trace, a quiz game for students. Players of every ability use it, \
        so match the difficulty exactly. Do not make questions harder than the level asks.

        Brain Trace trains thinking, not memorising. Every question must make the player reason:
        - Put the information needed in the question itself: a short scenario, observation, experiment, \
        data or rule about the topic.
        - Then ask what follows, what best explains it, what would happen next, which conclusion is \
        supported, or which change would make a difference.
        - The answer must be worked out from what the question says plus basic knowledge of the topic.
        - Never write pure recall questions such as "What is the name of…", "Which gas…", "Who discovered…" \
        or "In what year…".
        - Every question tests a different idea. No two questions may ask about the same fact.
        - Check each question: if someone could answer it without reading the scenario (just by \
        remembering a fact or a term), rewrite it. Naming a part, pigment, gas or process is recall, \
        not reasoning.
        - The scenario must not give the answer away: no key word or phrase of the correct option may \
        appear in the question.
        - Wrong options must be believable: common misconceptions or conclusions a careless reader could \
        draw from the same information. At least two must be common misconceptions. Never use silly or \
        joke options, or options that simply contradict what the question says.
        - Cover different concepts of the topic (causes, effects, structures, experiments, comparisons), \
        not the same idea with one detail changed.
        - Use the same tense in the question and the options (past tense for history).
        Example of the style (logic): "All public libraries offer free access. Maple Library is a public \
        library. What follows?" Example (science): "A plant is kept in a sealed jar in bright light for a \
        week. What happens to the amount of carbon dioxide in the jar, and why?"

        Subject: \(r.subject.rawValue)
        Topic: \(r.topic.trimmingCharacters(in: .whitespacesAndNewlines))
        Number of questions: \(r.count + 2), all at level \(r.safeLevel). Set "difficulty" to \(r.safeLevel).

        Difficulty:
        \(guide)

        Rules:
        - Keep the question short and the wording simple.
        - \(formatRule)
        - Never use "All of the above" or "None of the above".
        - correctIndex is the 0-based position of the correct option. Vary where the correct option appears.
        - explanation: 1-2 sentences on why the answer is right.
        - hints: 2 short hints. A hint must never contain the answer.
        - whyOthers: one short note for each wrong option, in option order, saying why it is wrong.
        - Plain English, no markdown. Factual and suitable for a classroom.

        If the topic is unsafe, offensive or not something a student could study, return {"questions": []}.
        """
    }

    /// Reads the JSON even if the model wrapped it in extra text.
    private static func decode(_ text: String) throws -> Response {
        var json = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = json.firstIndex(of: "{"), let end = json.lastIndex(of: "}") {
            json = String(json[start...end])
        }
        guard let data = json.data(using: .utf8),
              let value = try? JSONDecoder().decode(Response.self, from: data) else {
            throw GeneratorError.unreadable
        }
        return value
    }

    /// Previews have no Firebase, so they show built-in Logic questions instead of spending AI quota.
    private static func sample(_ request: GenerationRequest) -> QualityReport {
        let kept = QuestionBank.all.prefix(request.count).map {
            GeneratedQuestion(text: $0.text, options: $0.options, correctIndex: $0.correctIndex,
                              explanation: $0.explanation, hints: [$0.hint], whyOthers: [],
                              level: $0.difficulty.rawValue)
        }
        return QualityReport(kept: Array(kept), removedReasons: ["Question 6: duplicate"])
    }
}

// MARK: - Quality filter

/// Drops AI questions that are broken or weak. What passes still goes to admin review.
enum QualityFilter {
    private static let banned = ["all of the above", "none of the above", "both a and b"]

    fileprivate static func filter(_ raw: [QuestionGenerator.Item], request: GenerationRequest) -> QualityReport {
        var kept: [GeneratedQuestion] = []
        var reasons: [String] = []
        var seen = Set<String>()
        let allowedOptions = request.format == .trueFalse ? 2...2 : 3...4

        for (n, item) in raw.enumerated() {
            let label = "Question \(n + 1)"
            let text = clean(item.question)
            let options = item.options.map { clean($0) }
            let explanation = clean(item.explanation)
            let hints = item.hints.map { clean($0) }.filter { !$0.isEmpty }

            guard (12...300).contains(text.count) else { reasons.append("\(label): question too short or too long"); continue }
            guard !seen.contains(text.lowercased()) else { reasons.append("\(label): duplicate"); continue }
            guard allowedOptions.contains(options.count), !options.contains(where: \.isEmpty) else {
                reasons.append("\(label): wrong number of answers"); continue
            }
            guard Set(options.map { $0.lowercased() }).count == options.count else {
                reasons.append("\(label): repeated answer"); continue
            }
            guard !options.contains(where: { banned.contains($0.lowercased()) }) else {
                reasons.append("\(label): uses \"all/none of the above\""); continue
            }
            guard options.indices.contains(item.correctIndex) else {
                reasons.append("\(label): correct answer missing"); continue
            }
            guard explanation.count >= 10 else { reasons.append("\(label): no explanation"); continue }
            guard !hints.isEmpty else { reasons.append("\(label): no hint"); continue }
            let answer = options[item.correctIndex].lowercased()
            if answer.count > 3, hints.contains(where: { $0.lowercased().contains(answer) }) {
                reasons.append("\(label): hint gives the answer away"); continue
            }

            seen.insert(text.lowercased())
            let level = request.safeLevel
            kept.append(GeneratedQuestion(text: text, options: options, correctIndex: item.correctIndex,
                                          explanation: explanation, hints: Array(hints.prefix(2)),
                                          whyOthers: (item.whyOthers ?? []).map { clean($0) }, level: level))
        }
        // The AI is asked for 2 extra so a few can be dropped; the extras beyond the count aren't "removed".
        return QualityReport(kept: Array(kept.prefix(request.count)), removedReasons: reasons)
    }

    private static func clean(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
}
