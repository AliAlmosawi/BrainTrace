//
//  QuestionPool.swift
//  BrainTrace
//
//  Feature 14 · Question Reporting & Admin Review (Sayed Ali) – approved questions reach the game.
//
//  Before, rooms only used the questions written in the code (QuestionBank, 9 Logic
//  questions) and an admin's approval only changed the item in reviewQueue. Now an
//  approval also writes the questions to one shared collection that rooms read:
//
//    questionBank/{key} = { key, subject, text, options, correctIndex, explanation,
//                           hint, level, source, reviewID, updatedAt }
//
//  {key} comes from the question's original text (QuestionKey), so:
//    • approved AI questions (Feature 6) are added for their subject, and
//    • "Mark as fixed" on a reported question saves the corrected version under the
//      original's key, which replaces the built-in (or earlier) version in new rooms.
//

import Foundation
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// A stable ID for a question, made from its text (built-in questions get a new
/// UUID every launch, so the text is the only thing that stays the same).
enum QuestionKey {
    static func make(_ text: String) -> String {
        let normalized = text.lowercased()
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        // FNV-1a, 64-bit: short, stable across launches and devices.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in normalized.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return "q" + String(hash, radix: 16)
    }
}

/// One question that can be played in a room.
struct PooledQuestion: Hashable {
    let key: String
    let subject: QuizSubject
    let text: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
    let hint: String
    let level: Int          // 1–4

    init(builtIn question: Question, subject: QuizSubject = .logic) {
        key = QuestionKey.make(question.text)
        self.subject = subject
        text = question.text
        options = question.options
        correctIndex = question.correctIndex
        explanation = question.explanation
        hint = question.hint
        level = question.difficulty.rawValue
    }

    init?(key: String, data: [String: Any]) {
        guard let subject = QuizSubject(rawValue: data["subject"] as? String ?? ""),
              let text = data["text"] as? String,
              let options = data["options"] as? [String], options.count >= 2,
              let correctIndex = data["correctIndex"] as? Int,
              options.indices.contains(correctIndex) else { return nil }
        self.key = key
        self.subject = subject
        self.text = text
        self.options = options
        self.correctIndex = correctIndex
        explanation = data["explanation"] as? String ?? ""
        hint = data["hint"] as? String ?? ""
        level = min(max(data["level"] as? Int ?? 2, 1), 4)
    }
}

/// Every question rooms can use: the built-in ones plus everything admins approved.
@Observable
final class QuestionPool {
    static let shared = QuestionPool()

    /// Approved questions from Firestore, by key.
    private(set) var approved: [String: PooledQuestion] = [:]
    @ObservationIgnored private var listener: ListenerRegistration?

    private static var collection: CollectionReference { Firestore.firestore().collection("questionBank") }
    /// Built-in questions for every subject (SubjectQuestions.swift).
    private static let builtIn: [PooledQuestion] = QuestionBank.bySubject.flatMap { subject, questions in
        questions.map { PooledQuestion(builtIn: $0, subject: subject) }
    }

    /// Questions for one subject. An approved question with the same key as a
    /// built-in one is its fixed version and replaces it.
    func questions(for subject: QuizSubject) -> [PooledQuestion] {
        var byKey: [String: PooledQuestion] = [:]
        for question in Self.builtIn { byKey[question.key] = question }
        for question in approved.values {
            if let original = byKey[question.key] {
                // Keep the original's subject so a fix never moves a question elsewhere.
                byKey[question.key] = original.subject == question.subject ? question
                    : PooledQuestion(key: question.key, data: Self.data(for: question, subject: original.subject))
                    ?? original
            } else {
                byKey[question.key] = question
            }
        }
        return byKey.values.filter { $0.subject == subject }
    }

    /// Keeps `approved` up to date. Missing rule or offline: rooms use the built-in questions.
    func startListening() {
        guard listener == nil, FirebaseApp.app() != nil, Auth.auth().currentUser != nil else { return }
        listener = Self.collection.addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard error == nil, let snapshot else {
                    self.listener?.remove()
                    self.listener = nil      // try again next time
                    return
                }
                self.apply(snapshot.documents)
            }
        }
    }

    /// Fetches the latest approved questions once (used just before a room is created).
    func refresh() async {
        guard FirebaseApp.app() != nil, Auth.auth().currentUser != nil,
              let snapshot = try? await Self.collection.getDocuments() else { return }
        apply(snapshot.documents)
    }

    private func apply(_ documents: [QueryDocumentSnapshot]) {
        var result: [String: PooledQuestion] = [:]
        for document in documents {
            if let question = PooledQuestion(key: document.documentID, data: document.data()) {
                result[question.key] = question
            }
        }
        approved = result
    }

    // MARK: Publishing (called when an admin approves)

    /// What to write to questionBank when an admin approves (ReviewService does the writing).
    /// Reports: the corrected question replaces the reported one.
    /// AI Generator batches (sent before 31 Dec 2026; AI questions now stay in the host's room):
    /// every question is added for its subject.
    /// Quiz Creator quizzes stay with their author (Feature 12 shares them).
    static func entries(for group: ReviewGroup, questions: [ReviewQuestion],
                        decidedBy uid: String) -> [(document: DocumentReference, data: [String: Any])] {
        let item = group.lead
        let approved: [(key: String, question: ReviewQuestion)]
        switch item.kind {
        case .report:
            guard let fixed = questions.first, fixed.isComplete else { return [] }
            approved = [(group.questionKey ?? QuestionKey.make(item.questions.first?.text ?? fixed.text), fixed)]
        case .quiz:
            guard item.source == "AI Generator" else { return [] }
            approved = questions.filter(\.isComplete).map { (QuestionKey.make($0.text), $0) }
        }

        // A fix to a built-in question keeps that question's subject.
        let builtInSubjects = Dictionary(builtIn.map { ($0.key, $0.subject.rawValue) },
                                         uniquingKeysWith: { first, _ in first })
        return approved.map { entry in
            (collection.document(entry.key), [
                "key": entry.key,
                "subject": builtInSubjects[entry.key] ?? item.subject,
                "text": entry.question.text,
                "options": entry.question.options,
                "correctIndex": entry.question.correctIndex,
                "explanation": entry.question.explanation,
                "hint": entry.question.hint ?? "",
                "level": entry.question.level ?? item.level,
                "source": item.source,
                "reviewID": item.id,
                "approvedBy": uid,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        }
    }

    // MARK: Removing (admin "Questions in the game" screen)

    /// true when this approved question is the fixed version of a built-in one;
    /// removing it brings the original back instead of taking the question away.
    static func isFixOfBuiltIn(_ key: String) -> Bool {
        builtIn.contains { $0.key == key }
    }

    /// The subject a question is played in: a fix stays in the built-in question's subject.
    static func subject(of question: PooledQuestion) -> QuizSubject {
        builtIn.first { $0.key == question.key }?.subject ?? question.subject
    }

    /// Takes an approved question out of the game. New rooms stop using it at once.
    func remove(_ key: String) async throws {
        try await Self.collection.document(key).delete()
        approved[key] = nil
    }

    private static func data(for question: PooledQuestion, subject: QuizSubject) -> [String: Any] {
        ["subject": subject.rawValue, "text": question.text, "options": question.options,
         "correctIndex": question.correctIndex, "explanation": question.explanation,
         "hint": question.hint, "level": question.level]
    }
}
