//
//  QuizStore.swift
//  BrainTrace
//
//  Feature 12 · Quiz Creator (Ali Hubail).
//  The player's quizzes, saved on this device per Firebase account (like PlayerStore),
//  so they are still there after the app closes. A new account starts with none.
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

    var quizzes: [QuizDraft] = [] {
        didSet { if quizzes != oldValue { save() } }
    }

    /// A4 Cloud Progress Sync: when the list last changed (the newest list wins between phones).
    @ObservationIgnored private(set) var savedAt: Date?

    @ObservationIgnored private var userID: String?
    @ObservationIgnored private var isLoading = false
    private static let keyPrefix = "braintrace.quizzes."

    /// Called whenever the Firebase account changes (from RootView).
    func switchUser(id: String?) {
        guard id != userID else { return }
        userID = id
        isLoading = true
        defer { isLoading = false }
        quizzes = []
        savedAt = nil
        reviewMessage = nil
        guard let id, let data = UserDefaults.standard.data(forKey: Self.keyPrefix + id),
              let saved = try? JSONDecoder().decode([QuizDraft].self, from: data) else { return }
        quizzes = saved
        savedAt = UserDefaults.standard.object(forKey: Self.keyPrefix + id + ".savedAt") as? Date
    }

    private func save() {
        guard !isLoading, userID != nil else { return }
        savedAt = Date()
        saveOnPhone()
        PlayerStore.shared.cloudDataChanged()     // A4: quizzes follow the account
    }

    private func saveOnPhone() {
        guard let userID, let data = try? JSONEncoder().encode(quizzes) else { return }
        UserDefaults.standard.set(data, forKey: Self.keyPrefix + userID)
        UserDefaults.standard.set(savedAt, forKey: Self.keyPrefix + userID + ".savedAt")
    }

    /// A4: a newer list arrived from another phone.
    func applyCloud(_ cloudQuizzes: [QuizDraft], savedAt cloudSavedAt: Date?) {
        isLoading = true
        quizzes = cloudQuizzes
        isLoading = false
        savedAt = cloudSavedAt
        saveOnPhone()
    }

    /// Deletes a quiz the player no longer wants. Its review item (if any) stays with the admins.
    func remove(_ id: UUID) {
        quizzes.removeAll { $0.id == id }
    }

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
                // It never reached the admins: back to a draft so it can be sent again.
                if let index = quizzes.firstIndex(where: { $0.id == id }), quizzes[index].status == .pending {
                    quizzes[index].status = .draft
                    quizzes[index].submittedAt = nil
                }
            }
        }
    }

    /// Applies admin decisions (approved / sent back) to this player's quizzes.
    func refreshReviews() async {
        guard let decisions = try? await ReviewService.quizDecisions() else { return }
        for index in quizzes.indices {
            guard let decision = decisions[quizzes[index].id] else { continue }
            // Already approved: an admin may have corrected a question after a report.
            if quizzes[index].status == .approved, decision.status == .approved {
                quizzes[index].applyCorrections(decision.questions)
            }
            guard quizzes[index].status == .pending else { continue }
            if decision.status != .open { quizzes[index].applyCorrections(decision.questions) }
            switch decision.status {
            case .approved:
                quizzes[index].status = .approved
            case .rejected:
                quizzes[index].status = .rejected
                quizzes[index].reviewNote = decision.decisionNote
                // Each rejected question carries its own reason (questions can't change while pending).
                if decision.verdicts.count == quizzes[index].questions.count {
                    for (n, verdict) in decision.verdicts.enumerated() {
                        quizzes[index].questions[n].reviewNote = verdict.authorNote
                    }
                }
            case .open:
                break
            }
        }
    }
}

private extension QuizDraft {
    /// Takes over what an admin changed. Admins can edit questions but not add, remove or reorder them.
    mutating func applyCorrections(_ reviewed: [ReviewQuestion]) {
        guard reviewed.count == questions.count else { return }
        for (index, question) in reviewed.enumerated() {
            questions[index].text = question.text
            questions[index].options = question.options
            questions[index].correctIndex = question.correctIndex
            questions[index].explanation = question.explanation
        }
    }
}
