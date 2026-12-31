//
//  ReviewItem.swift
//  BrainTrace
//
//  Feature 14 · Question Reporting & Admin Review (Sayed Ali).
//  Everything an admin has to look at lives in one Firestore collection,
//  reviewQueue/{id}. Two kinds of item go in:
//    • report – a player flagged a question they played (room or practice)
//    • quiz   – a player sent a quiz from the Quiz Creator for review
//
//  Document layout:
//    kind ("report" | "quiz"), status ("open" | "approved" | "rejected"),
//    title, subject, level, source, questions: [{ text, options, correctIndex, explanation }],
//    reason, note, submittedBy (uid), submitterName, createdAt,
//    decidedBy, decidedAt, decisionNote,
//    questionKey (reports: which question was reported, see QuestionPool)
//

import Foundation
import FirebaseFirestore

enum ReviewKind: String {
    case report, quiz
}

enum ReviewStatus: String {
    case open, approved, rejected
}

/// Why a player reported a question.
enum ReportReason: String, CaseIterable, Identifiable {
    case wrongAnswer, unclear, typo, offensive, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .wrongAnswer: "The marked answer is wrong"
        case .unclear:     "The question is unclear"
        case .typo:        "Spelling or typing mistake"
        case .offensive:   "Offensive or inappropriate"
        case .other:       "Something else"
        }
    }

    var shortLabel: String {
        switch self {
        case .wrongAnswer: "Wrong answer"
        case .unclear:     "Unclear"
        case .typo:        "Typo"
        case .offensive:   "Offensive"
        case .other:       "Other"
        }
    }
}

/// One multiple-choice question inside a review item. Editable by the admin.
struct ReviewQuestion: Identifiable, Hashable {
    var id = UUID()
    var text: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
    /// Kept so an approved question plays the same in rooms (nil = not known).
    var level: Int? = nil
    var hint: String? = nil
    /// The question's key in the game (QuestionPool), when it came from a room.
    var sourceKey: String? = nil

    init(text: String, options: [String], correctIndex: Int, explanation: String,
         level: Int? = nil, hint: String? = nil) {
        self.text = text
        self.options = options
        self.correctIndex = correctIndex
        self.explanation = explanation
        self.level = level
        self.hint = hint
    }

    init(_ question: RoomQuestion) {
        self.init(text: question.text, options: question.options,
                  correctIndex: question.correctIndex, explanation: question.explanation,
                  level: question.level, hint: question.hint)
        sourceKey = question.key
    }

    init(_ question: Question) {
        self.init(text: question.text, options: question.options,
                  correctIndex: question.correctIndex, explanation: question.explanation,
                  level: question.difficulty.rawValue, hint: question.hint)
    }

    init(_ question: QuizQuestionDraft) {
        self.init(text: question.text, options: question.options,
                  correctIndex: question.correctIndex, explanation: question.explanation)
    }

    init?(data: [String: Any]) {
        guard let text = data["text"] as? String,
              let options = data["options"] as? [String],
              let correctIndex = data["correctIndex"] as? Int else { return nil }
        self.init(text: text, options: options, correctIndex: correctIndex,
                  explanation: data["explanation"] as? String ?? "",
                  level: data["level"] as? Int, hint: data["hint"] as? String)
    }

    var firestoreData: [String: Any] {
        var data: [String: Any] = ["text": text, "options": options,
                                   "correctIndex": correctIndex, "explanation": explanation]
        if let level { data["level"] = level }
        if let hint { data["hint"] = hint }
        return data
    }

    /// Text and every option are filled in, and no two answers are the same.
    var isComplete: Bool {
        let blank = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return !blank(text) && !options.contains(where: blank) && !options.hasRepeatedAnswer
            && options.indices.contains(correctIndex)
    }
}

struct ReviewItem: Identifiable {
    let id: String
    let kind: ReviewKind
    let status: ReviewStatus
    let title: String
    let subject: String
    let level: Int
    let source: String              // e.g. "Room BT7K2P", "Practice", "Quiz Creator"
    let questions: [ReviewQuestion]
    let reason: ReportReason?
    let note: String
    let submittedBy: String
    let submitterName: String
    let createdAt: Date
    let decisionNote: String
    /// Reports only: the reported question's key in the game (nil on older reports).
    let questionKey: String?
    /// Reports only: the player's quiz the question came from (nil = a question of the game).
    let quizID: String?

    init?(id: String, data: [String: Any]) {
        guard let kind = ReviewKind(rawValue: data["kind"] as? String ?? ""),
              let status = ReviewStatus(rawValue: data["status"] as? String ?? "") else { return nil }
        self.id = id
        self.kind = kind
        self.status = status
        title = data["title"] as? String ?? "Untitled"
        subject = data["subject"] as? String ?? ""
        level = data["level"] as? Int ?? 2
        source = data["source"] as? String ?? ""
        questions = (data["questions"] as? [[String: Any]] ?? []).compactMap { ReviewQuestion(data: $0) }
        reason = ReportReason(rawValue: data["reason"] as? String ?? "")
        note = data["note"] as? String ?? ""
        submittedBy = data["submittedBy"] as? String ?? ""
        submitterName = data["submitterName"] as? String ?? "Player"
        // Server timestamps are nil in the first local snapshot; treat as "now".
        createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
        decisionNote = data["decisionNote"] as? String ?? ""
        questionKey = data["questionKey"] as? String
        quizID = data["quizID"] as? String
    }

    /// "Logic · Level 2 · Room BT7K2P"
    var metaLine: String {
        [subject, "Level \(level)", source].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var kindLabel: String {
        switch kind {
        case .report: "Reported · \(reason?.shortLabel ?? "Other")"
        case .quiz:   "Quiz · \(questions.count) question\(questions.count == 1 ? "" : "s")"
        }
    }
}
