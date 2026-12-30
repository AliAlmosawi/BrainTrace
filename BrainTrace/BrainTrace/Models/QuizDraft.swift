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

enum QuizStatus: String, Codable {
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
struct QuizQuestionDraft: Identifiable, Hashable, Codable {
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

struct QuizDraft: Identifiable, Hashable, Codable {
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

    /// The subject as one of the game's subjects (older quizzes stored free text).
    var quizSubject: QuizSubject {
        QuizSubject.allCases.first { $0.rawValue.lowercased() == subject.qcTrimmed.lowercased() } ?? .logic
    }

    /// Rooms need at least this many questions (same as RoomService.minimumQuestions).
    static let minimumQuestions = 3
    var completeQuestionCount: Int { questions.filter(\.isComplete).count }
    /// Enough complete questions to send for review and play in a room.
    var hasEnoughQuestions: Bool { completeQuestionCount >= Self.minimumQuestions }

    /// Only quizzes an admin approved can be played in a room (Feature 14 review).
    var canUseInRoom: Bool { status == .approved && hasEnoughQuestions }
}
