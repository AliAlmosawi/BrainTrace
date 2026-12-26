//
//  QuizStore.swift
//  BrainTrace
//
//  Feature 12 · Quiz Creator (Ali Hubail).
//  Keeps the player's quizzes in memory. They reset when the app closes;
//  saving them online is a later step.
//
//  Feature 14 (Sayed Ali): one shared store so quizzes survive closing the
//  Quiz Creator, submissions go to the admin review queue in Firestore, and
//  admin decisions come back with `refreshReviews()`.
//

import Foundation
import Observation

@Observable
final class QuizStore {
    static let shared = QuizStore()

    var quizzes: [QuizDraft] = QuizStore.sample

    /// Shown when sending a quiz to the review queue failed.
    private(set) var reviewMessage: String?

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

    /// Moves a draft to "pending review" and sends it to the admin queue.
    func submit(_ id: UUID) {
        guard let index = quizzes.firstIndex(where: { $0.id == id }) else { return }
        quizzes[index].status = .pending
        quizzes[index].submittedAt = Date()
        quizzes[index].updatedAt = Date()
        quizzes[index].reviewNote = nil
        let quiz = quizzes[index]
        reviewMessage = nil
        Task {
            do {
                try await ReviewService.submit(quiz)
            } catch {
                reviewMessage = ReviewError(error).localizedDescription
            }
        }
    }

    /// Applies admin decisions (approved / sent back) to this player's quizzes.
    func refreshReviews() async {
        guard let decisions = try? await ReviewService.quizDecisions() else { return }
        for index in quizzes.indices {
            guard quizzes[index].status == .pending,
                  let decision = decisions[quizzes[index].id] else { continue }
            switch decision.status {
            case .approved:
                quizzes[index].status = .approved
            case .rejected:
                quizzes[index].status = .rejected
                quizzes[index].reviewNote = decision.note
            case .open:
                break
            }
        }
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
