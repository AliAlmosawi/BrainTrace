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
//    questionReviews (quizzes: the admin's decision on each question, in order: [{ approved, reason, comment }]),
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

/// An admin's decision on one question of a submitted quiz.
struct QuestionVerdict: Hashable {
    var isApproved: Bool
    var reason: ReportReason? = nil
    var comment = ""

    /// Short enough to read at a glance on the author's question list.
    static let commentLimit = 200

    init(isApproved: Bool, reason: ReportReason? = nil, comment: String = "") {
        self.isApproved = isApproved
        self.reason = reason
        self.comment = comment
    }

    init(data: [String: Any]) {
        isApproved = data["approved"] as? Bool ?? true
        reason = ReportReason(rawValue: data["reason"] as? String ?? "")
        comment = data["comment"] as? String ?? ""
    }

    private var cleanComment: String { comment.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// A rejection needs a reason, and "Something else" has to say what.
    var isFinished: Bool { isApproved || (reason != nil && (reason != .other || !cleanComment.isEmpty)) }

    var firestoreData: [String: Any] {
        ["approved": isApproved, "reason": isApproved ? "" : reason?.rawValue ?? "",
         "comment": isApproved ? "" : cleanComment]
    }

    /// What the author sees on the question, nil when it's fine.
    var authorNote: String? {
        guard !isApproved else { return nil }
        let label = reason == .other ? nil : reason?.label
        let parts = [label, cleanComment.isEmpty ? nil : cleanComment].compactMap { $0 }
        return parts.isEmpty ? "This question needs changes" : parts.joined(separator: ": ")
    }
}

/// One multiple-choice question inside a review item. Editable by the admin when it was reported.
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
    /// Quizzes only: the decision on each question, in order (empty until an admin decided).
    let verdicts: [QuestionVerdict]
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
        verdicts = (data["questionReviews"] as? [[String: Any]] ?? []).map { QuestionVerdict(data: $0) }
        questionKey = data["questionKey"] as? String
        quizID = data["quizID"] as? String
    }

    /// "Logic · Medium · Room BT7K2P"
    var metaLine: String {
        [subject, Difficulty.title(for: level), source].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var kindLabel: String {
        switch kind {
        case .report: "Reported · \(reason?.shortLabel ?? "Other")"
        case .quiz:   "Quiz · \(questions.count) question\(questions.count == 1 ? "" : "s")"
        }
    }

    /// Reports of exactly the same question (same quiz, wording, answers and marked answer)
    /// share this ID. A quiz is always on its own.
    var groupID: String {
        guard kind == .report, let question = questions.first else { return id }
        return ([quizID ?? "", question.text, String(question.correctIndex)] + question.options)
            .joined(separator: "\u{1F}")
    }
}

/// One card in the admin queue: a quiz, or every open report of the same question.
struct ReviewGroup: Identifiable {
    let id: String
    /// Oldest first, never empty.
    private(set) var items: [ReviewItem]

    init(_ first: ReviewItem) {
        id = first.groupID
        items = [first]
    }

    /// Puts reports of the same question together, keeping the order of `items`.
    static func grouping(_ items: [ReviewItem]) -> [ReviewGroup] {
        var groups: [ReviewGroup] = []
        var positions: [String: Int] = [:]
        for item in items {
            if let position = positions[item.groupID] {
                groups[position].items.append(item)
            } else {
                positions[item.groupID] = groups.count
                groups.append(ReviewGroup(item))
            }
        }
        return groups
    }

    /// The oldest one: it stands for the whole group.
    var lead: ReviewItem { items[0] }
    var isReport: Bool { lead.kind == .report }
    var playerCount: Int { Set(items.map(\.submittedBy)).count }

    /// "Reported by 10 players"
    var reportedByText: String {
        "Reported by \(playerCount) player\(playerCount == 1 ? "" : "s")"
    }

    /// Why players reported it, most common reason first.
    var reasons: [(reason: ReportReason, count: Int)] {
        Dictionary(grouping: items, by: { $0.reason ?? .other })
            .map { (reason: $0.key, count: $0.value.count) }
            .sorted { $0.count == $1.count ? $0.reason.rawValue < $1.reason.rawValue : $0.count > $1.count }
    }

    /// "Wrong answer 6 · Typo 4", or just "Wrong answer" when everyone gave the same reason.
    var reasonsText: String {
        let reasons = self.reasons
        guard reasons.count > 1 else { return reasons.first?.reason.shortLabel ?? "Other" }
        return reasons.map { "\($0.reason.shortLabel) \($0.count)" }.joined(separator: " · ")
    }

    /// Subject and difficulty, plus where it came from when that's the same for everyone.
    var metaLine: String {
        guard Set(items.map(\.source)).count > 1 else { return lead.metaLine }
        return [lead.subject, Difficulty.title(for: lead.level)].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The reported question's key in the game. A report can carry a key made from the current
    /// wording instead of the original one, so a key that differs from the wording wins.
    var questionKey: String? {
        guard let text = lead.questions.first?.text else { return lead.questionKey }
        let keys = items.compactMap(\.questionKey)
        return keys.first { $0 != QuestionKey.make(text) } ?? keys.first
    }
}
