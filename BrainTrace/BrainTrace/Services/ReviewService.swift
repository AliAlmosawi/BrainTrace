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
    case notSignedIn, unavailable
    case other(String)

    var errorDescription: String? {
        switch self {
        case .notSignedIn: "Log in to send this."
        case .unavailable: "Reviews aren't available right now. Try again later."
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

    /// Approves or rejects an item. `questions` holds any edits the admin made.
    /// Approving also puts the questions into the game (QuestionPool): a fixed report
    /// replaces the reported question and approved AI questions are added to rooms.
    static func decide(_ item: ReviewItem, status: ReviewStatus,
                       questions: [ReviewQuestion], note: String) async throws {
        let uid = try currentUserID()
        if status == .approved, item.kind == .report, let quizID = item.quizID {
            try await correctQuiz(quizID, original: item.questions.first, fixed: questions.first)
        } else if status == .approved {
            do {
                try await QuestionPool.publish(item, questions: questions, decidedBy: uid)
            } catch {
                let nsError = error as NSError
                if nsError.domain == FirestoreErrorDomain,
                   FirestoreErrorCode.Code(rawValue: nsError.code) == .permissionDenied {
                    throw ReviewError.other("Approved questions can't reach the game yet. Add the \"questionBank\" rule in the Firebase console.")
                }
                throw ReviewError(error)
            }
        }
        do {
            try await queue.document(item.id).updateData([
                "status": status.rawValue,
                "questions": questions.map(\.firestoreData),
                "decisionNote": note.trimmingCharacters(in: .whitespacesAndNewlines),
                "decidedBy": uid,
                "decidedAt": FieldValue.serverTimestamp()
            ])
        } catch {
            throw ReviewError(error)
        }
    }
}

extension ReviewService {
    /// Puts a corrected question into the player's quiz it came from. The author's phone picks
    /// it up in `QuizStore.refreshReviews()`; the game's own questions aren't touched.
    private static func correctQuiz(_ quizID: String, original: ReviewQuestion?, fixed: ReviewQuestion?) async throws {
        guard let original, let fixed else { return }
        do {
            let document = Firestore.firestore().collection("reviewQueue").document(quizID)
            var questions = try await document.getDocument().data()?["questions"] as? [[String: Any]] ?? []
            guard let index = questions.firstIndex(where: { $0["text"] as? String == original.text }) else {
                throw ReviewError.other("This question isn't in the quiz any more, so there's nothing to correct. You can dismiss the report.")
            }
            questions[index] = fixed.firestoreData
            try await document.updateData(["questions": questions])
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

    var reports: [ReviewItem] { items.filter { $0.kind == .report } }
    var quizzes: [ReviewItem] { items.filter { $0.kind == .quiz } }

    func item(_ id: String) -> ReviewItem? { items.first { $0.id == id } }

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
