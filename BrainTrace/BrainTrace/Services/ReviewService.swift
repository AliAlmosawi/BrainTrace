//
//  ReviewService.swift
//  BrainTrace
//
//  Feature 14 · Question Reporting & Admin Review (Sayed Ali).
//  Sends player reports and Quiz Creator submissions to Firestore, and lets
//  admins approve or reject them. `ReviewQueue` keeps the admin list live.
//

import Foundation
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

enum ReviewError: LocalizedError {
    case notSignedIn, unavailable, alreadyHandled, notInQuiz
    case other(String)

    var errorDescription: String? {
        switch self {
        case .notSignedIn: "Log in to send this."
        case .unavailable: "Reviews aren't available right now. Try again later."
        case .alreadyHandled: "Another admin already handled this."
        case .notInQuiz: "This question isn't in the quiz any more, so there's nothing to correct. You can dismiss the report."
        case .other(let message): message
        }
    }

    init(_ error: Error) {
        if let reviewError = error as? ReviewError {
            self = reviewError
            return
        }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain {
            switch FirestoreErrorCode.Code(rawValue: nsError.code) {
            case .permissionDenied:
                self = .other("You can't send or review questions right now.")
            case .unavailable, .deadlineExceeded:
                self = .other("Can't reach the server. Check your internet connection and try again.")
            default:
                self = .other(error.localizedDescription)
            }
        } else {
            self = .other(error.localizedDescription)
        }
    }
}

enum ReviewService {
    private static var queue: CollectionReference { Firestore.firestore().collection("reviewQueue") }

    /// The signed-in Firebase user, or an error.
    private static func currentUserID() throws -> String {
        guard FirebaseApp.app() != nil else { throw ReviewError.unavailable }
        guard let uid = Auth.auth().currentUser?.uid else { throw ReviewError.notSignedIn }
        return uid
    }

    // MARK: Players

    /// A player flags a question they just played.
    static func report(_ question: ReviewQuestion, subject: String, level: Int, source: String,
                       reason: ReportReason, note: String, quizID: String? = nil) async throws {
        let uid = try currentUserID()
        let key = question.sourceKey ?? QuestionKey.make(question.text)
        var data: [String: Any] = [
            "kind": ReviewKind.report.rawValue,
            "status": ReviewStatus.open.rawValue,
            "title": question.text.count > 80 ? String(question.text.prefix(79)) + "…" : question.text,
            "subject": subject,
            "level": level,
            "source": source,
            "questions": [question.firestoreData],
            "questionKey": key,
            "reason": reason.rawValue,
            "note": note.trimmingCharacters(in: .whitespacesAndNewlines),
            "submittedBy": uid,
            "submitterName": PlayerStore.shared.displayName,
            "createdAt": FieldValue.serverTimestamp()
        ]
        if let quizID { data["quizID"] = quizID }
        do {
            // One report per player and question: reporting it again replaces the first one.
            try await queue.document("report-\(uid)-\(key)").setData(data)
        } catch {
            throw ReviewError(error)
        }
    }

    /// The Quiz Creator sends a finished quiz for review. The document ID is the
    /// quiz's ID, so sending it again after changes replaces the old entry.
    static func submit(_ quiz: QuizDraft) async throws {
        let uid = try currentUserID()
        let data: [String: Any] = [
            "kind": ReviewKind.quiz.rawValue,
            "status": ReviewStatus.open.rawValue,
            "title": quiz.displayTitle,
            "subject": quiz.subject,
            "level": quiz.level,
            "source": "Quiz Creator",
            "questions": quiz.questions.map { ReviewQuestion($0).firestoreData },
            "note": "",
            "submittedBy": uid,
            "submitterName": PlayerStore.shared.displayName,
            "createdAt": FieldValue.serverTimestamp(),
            "decisionNote": ""
        ]
        do {
            try await queue.document(quiz.id.uuidString).setData(data)
        } catch {
            throw ReviewError(error)
        }
    }

    /// Admin decisions on this player's quizzes, keyed by quiz ID.
    static func quizDecisions() async throws -> [UUID: ReviewItem] {
        let uid = try currentUserID()
        do {
            let snapshot = try await queue.whereField("submittedBy", isEqualTo: uid).getDocuments()
            var result: [UUID: ReviewItem] = [:]
            for document in snapshot.documents {
                guard let item = ReviewItem(id: document.documentID, data: document.data()),
                      item.kind == .quiz,
                      let quizID = UUID(uuidString: item.id) else { continue }
                result[quizID] = item
            }
            return result
        } catch {
            throw ReviewError(error)
        }
    }

    // MARK: Admins

    /// Approves or rejects a quiz, or every report of one question together. `questions` holds
    /// any edits the admin made to a reported question. Approving a report also puts the corrected question into the
    /// game (QuestionPool), or into the player's quiz it came from.
    ///
    /// Everything happens in one transaction: if another admin decided first, nothing is
    /// changed and `alreadyHandled` is thrown.
    static func decide(_ group: ReviewGroup, status: ReviewStatus,
                       questions: [ReviewQuestion], verdicts: [QuestionVerdict] = [], note: String) async throws {
        let uid = try currentUserID()
        let documents = group.items.map { queue.document($0.id) }
        var decision: [String: Any] = [
            "status": status.rawValue,
            "decisionNote": note.trimmingCharacters(in: .whitespacesAndNewlines),
            "decidedBy": uid,
            "decidedAt": FieldValue.serverTimestamp()
        ]
        // Admins only change reported questions. A submitted quiz keeps its author's words.
        if group.isReport {
            decision["questions"] = questions.map(\.firestoreData)
        } else {
            decision["questionReviews"] = verdicts.map(\.firestoreData)
        }

        // Where a correction goes: the player's quiz, or the questions of the game.
        var quizDocument: DocumentReference?
        var published: [(document: DocumentReference, data: [String: Any])] = []
        if status == .approved {
            if group.isReport, let quizID = group.lead.quizID {
                quizDocument = queue.document(quizID)
            } else {
                published = QuestionPool.entries(for: group, questions: questions, decidedBy: uid)
            }
        }
        let reportedText = group.lead.questions.first?.text
        let corrected = questions.first?.firestoreData
        let openStatus = ReviewStatus.open.rawValue
        let alreadyHandled = ReviewError.alreadyHandled as NSError
        let notInQuiz = ReviewError.notInQuiz as NSError

        do {
            // The block runs off the main thread, so it only uses the values prepared above.
            _ = try await Firestore.firestore().runTransaction { [quizDocument, published, decision] transaction, errorPointer in
                do {
                    // A transaction has to read everything before it writes.
                    for document in documents {
                        guard try transaction.getDocument(document).data()?["status"] as? String == openStatus else {
                            errorPointer?.pointee = alreadyHandled
                            return nil
                        }
                    }
                    if let quizDocument, let corrected {
                        var quizQuestions = try transaction.getDocument(quizDocument)
                            .data()?["questions"] as? [[String: Any]] ?? []
                        guard let index = quizQuestions.firstIndex(where: { $0["text"] as? String == reportedText }) else {
                            errorPointer?.pointee = notInQuiz
                            return nil
                        }
                        // The author's phone picks it up in `QuizStore.refreshReviews()`.
                        quizQuestions[index] = corrected
                        transaction.updateData(["questions": quizQuestions], forDocument: quizDocument)
                    }
                    for entry in published {
                        transaction.setData(entry.data, forDocument: entry.document)
                    }
                    for document in documents {
                        transaction.updateData(decision, forDocument: document)
                    }
                } catch {
                    errorPointer?.pointee = error as NSError
                }
                return nil
            }
        } catch {
            throw ReviewError(error)
        }
    }
}

/// Live list of open review items for the admin queue.
@Observable
final class ReviewQueue {
    private(set) var items: [ReviewItem] = []
    private(set) var isLoading = true
    private(set) var errorMessage: String?

    @ObservationIgnored private var listener: ListenerRegistration?

    /// Everything waiting, with reports of the same question in one group.
    var groups: [ReviewGroup] { ReviewGroup.grouping(items) }

    func group(_ id: String) -> ReviewGroup? { groups.first { $0.id == id } }

    func startListening() {
        guard listener == nil else { return }
        guard FirebaseApp.app() != nil else {
            isLoading = false
            return
        }
        // Only an equality filter, so no composite index is needed; sorted here instead.
        listener = Firestore.firestore().collection("reviewQueue")
            .whereField("status", isEqualTo: ReviewStatus.open.rawValue)
            .addSnapshotListener { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.isLoading = false
                    if let error {
                        self.errorMessage = ReviewError(error).localizedDescription
                        return
                    }
                    self.errorMessage = nil
                    self.items = (snapshot?.documents ?? [])
                        .compactMap { ReviewItem(id: $0.documentID, data: $0.data()) }
                        .sorted { $0.createdAt < $1.createdAt }     // oldest first
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }
}
