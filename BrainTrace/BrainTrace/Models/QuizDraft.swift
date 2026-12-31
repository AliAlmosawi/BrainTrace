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
    var correctIndex = -1                       // -1 = the author has not chosen yet
    var explanation = ""
    /// Why an admin rejected this question, until the author changes it.
    var reviewNote: String? = nil

    /// A question can be saved when the question, all four answers and the explanation are filled in,
    /// and the author has picked which answer is correct.
    var isComplete: Bool {
        !text.qcTrimmed.isEmpty
        && options.indices.contains(correctIndex)
        && options.allSatisfy { !$0.qcTrimmed.isEmpty }
        && !options.hasRepeatedAnswer
        && !explanation.qcTrimmed.isEmpty
    }

    /// What is still missing before the question can be saved (nil when it is complete).
    var missingSummary: String? {
        var missing: [String] = []
        if text.qcTrimmed.isEmpty { missing.append("the question") }
        if options.contains(where: { $0.qcTrimmed.isEmpty }) { missing.append("all four answers") }
        if options.hasRepeatedAnswer { missing.append("different answers (two are the same)") }
        if !options.indices.contains(correctIndex) { missing.append("the correct answer") }
        if explanation.qcTrimmed.isEmpty { missing.append("the explanation") }
        guard !missing.isEmpty else { return nil }
        return "Still needed: " + missing.joined(separator: ", ") + "."
    }

    var correctAnswer: String { options.indices.contains(correctIndex) ? options[correctIndex] : "" }
}

extension [String] {
    /// true when two filled-in answers are the same. Capitals count ("mW" isn't "MW").
    var hasRepeatedAnswer: Bool {
        let filled = map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return Set(filled).count < filled.count
    }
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

    /// The difficulty as a word: Easy, Medium, Hard or Expert.
    var levelName: String { Difficulty(rawValue: level)?.title ?? "Medium" }

    /// "Logic · Medium · 3 questions"
    var summaryLine: String {
        let subjectPart = subject.qcTrimmed.isEmpty ? "" : "\(subject.qcTrimmed) · "
        return "\(subjectPart)\(levelName) · \(questionCountText)"
    }

    /// The subject as one of the game's four; an "Others" topic falls back to Logic, so check `isCustomSubject`.
    var quizSubject: QuizSubject {
        QuizSubject.allCases.first { $0.rawValue.lowercased() == subject.qcTrimmed.lowercased() } ?? .logic
    }

    /// true for an "Others" quiz, whose subject is a typed topic (e.g. "Football").
    var isCustomSubject: Bool {
        !subject.qcTrimmed.isEmpty
        && !QuizSubject.allCases.contains { $0.rawValue.lowercased() == subject.qcTrimmed.lowercased() }
    }
    static let customSubjectLimit = 30

    /// Rooms need at least this many questions (same as RoomService.minimumQuestions).
    static let minimumQuestions = 3
    var completeQuestionCount: Int { questions.filter(\.isComplete).count }
    /// Enough complete questions to send for review and play in a room.
    var hasEnoughQuestions: Bool { completeQuestionCount >= Self.minimumQuestions }

    /// Questions an admin rejected that haven't been changed yet.
    var questionsToFix: Int { questions.filter { $0.reviewNote != nil }.count }

    /// Only quizzes an admin approved can be played in a room (Feature 14 review).
    var canUseInRoom: Bool { status == .approved && hasEnoughQuestions }
}
