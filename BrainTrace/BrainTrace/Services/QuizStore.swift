//
//  QuizStore.swift
//  BrainTrace
//
//  Feature 12 · Quiz Creator (Ali Hubail).
//  Keeps the player's quizzes in memory. They reset when the app closes;
//  saving them online is a later step.
//

import Foundation
import Observation

@Observable
final class QuizStore {
    var quizzes: [QuizDraft] = QuizStore.sample

    func quiz(_ id: UUID) -> QuizDraft? {
        quizzes.first { $0.id == id }
    }

    func add(_ quiz: QuizDraft) {
        quizzes.insert(quiz, at: 0)
    }

    func update(_ quiz: QuizDraft) {
        guard let index = quizzes.firstIndex(where: { $0.id == quiz.id }) else { return }
        var saved = quiz
        saved.updatedAt = Date()
        quizzes[index] = saved
    }

    /// Moves a draft to "pending review". (There is no admin review backend yet.)
    func submit(_ id: UUID) {
        guard let index = quizzes.firstIndex(where: { $0.id == id }) else { return }
        quizzes[index].status = .pending
        quizzes[index].submittedAt = Date()
        quizzes[index].updatedAt = Date()
    }

    // MARK: - Demo data (the three cards in Figma 19.1)
    // Replace `sample` with `[]` to start with an empty list.

    private static var sampleQuestions: [QuizQuestionDraft] {
        [
            QuizQuestionDraft(
                title: "Number patterns",
                text: "What comes next: 3, 6, 12, 24, ...?",
                options: ["36", "48", "54", "72"],
                correctIndex: 1,
                explanation: "Double each number. 24 × 2 = 48."
            ),
            QuizQuestionDraft(
                title: "Shape logic",
                text: "Which shape has exactly three sides?",
                options: ["Triangle", "Square", "Circle", "Hexagon"],
                correctIndex: 0,
                explanation: "A triangle has three straight sides."
            ),
            QuizQuestionDraft(
                title: "Cause and effect",
                text: "If a lamp is on, the room is lit. It is on. What follows?",
                options: ["The room is lit", "The room is dark", "The lamp is off", "Nothing follows"],
                correctIndex: 0,
                explanation: "The lamp is on, so the room is lit."
            )
        ]
    }

    static var sample: [QuizDraft] {
        [
            QuizDraft(title: "Everyday reasoning", subject: "Logic", level: 2,
                      secondsPerQuestion: 30, questions: sampleQuestions, status: .draft),
            QuizDraft(title: "Everyday reasoning", subject: "Logic", level: 2,
                      secondsPerQuestion: 30, questions: sampleQuestions, status: .pending,
                      submittedAt: Date()),
            QuizDraft(title: "Number trails", subject: "Logic", level: 2,
                      secondsPerQuestion: 30, questions: sampleQuestions, status: .approved)
        ]
    }
}
