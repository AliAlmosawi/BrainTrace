//
//  QuizDraft.swift
//  BrainTrace
//
//  Feature 12 · Quiz Creator (Ali Hubail).
//  The quizzes a player writes: a quiz has settings and a list of questions.
//

import Foundation

private extension String {
    var qcTrimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

enum QuizStatus: String {
    case draft, pending, approved
    case rejected       // an admin sent it back for changes (Feature 14)

    var label: String {
        switch self {
        case .draft: return "Draft"
        case .pending: return "Pending"
        case .approved: return "Approved"
        case .rejected: return "Needs changes"
        }
    }
}

/// One multiple-choice question the player wrote.
struct QuizQuestionDraft: Identifiable, Equatable {
    var id = UUID()
    var title = ""                              // short label, e.g. "Number patterns"
    var text = ""
    var options = ["", "", "", ""]              // A, B, C, D
    var correctIndex = 0
    var explanation = ""

    /// A question can be saved when the question, all four answers and the explanation are filled in.
    var isComplete: Bool {
        !text.qcTrimmed.isEmpty
        && options.allSatisfy { !$0.qcTrimmed.isEmpty }
        && !explanation.qcTrimmed.isEmpty
    }

    var correctAnswer: String { options[correctIndex] }
}

struct QuizDraft: Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var subject = ""
    var level = 2                               // 1...4, same scale as practice difficulty
    var secondsPerQuestion = 30
    var questions: [QuizQuestionDraft] = []
    var status: QuizStatus = .draft
    var updatedAt = Date()
    var submittedAt: Date? = nil
    var reviewNote: String? = nil               // the admin's note when sent back

    var isNamed: Bool { !title.qcTrimmed.isEmpty }
    var displayTitle: String { isNamed ? title.qcTrimmed : "Untitled quiz" }

    var questionCountText: String {
        questions.count == 1 ? "1 question" : "\(questions.count) questions"
    }

    /// "Logic · Level 2 · 3 questions"
    var summaryLine: String {
        let subjectPart = subject.qcTrimmed.isEmpty ? "" : "\(subject.qcTrimmed) · "
        return "\(subjectPart)Level \(level) · \(questionCountText)"
    }

    /// Demo link shown in the share sheet (nothing is published online).
    var shareLink: String {
        let slug = displayTitle.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .joined(separator: "-")
        return "braintrace.app/q/\(slug)"
    }
}
