import Foundation
import CryptoKit
import FirebaseCore
import FirebaseFirestore

enum HintStore {
    private static let collection = "hintCache"

    static func load(for question: Question) async -> String? {
        guard FirebaseApp.app() != nil else { return nil }
        let ref = Firestore.firestore()
            .collection(collection)
            .document(documentID(for: question))
        do {
            let snapshot = try await ref.getDocument()
            return snapshot.data()?["hint"] as? String
        } catch {
            print("Hint store read error: \(error)")
            return nil
        }
    }

    // Fire and forget: the player never waits for the write
    static func save(_ hint: String, for question: Question) {
        guard FirebaseApp.app() != nil else { return }
        let ref = Firestore.firestore()
            .collection(collection)
            .document(documentID(for: question))
        ref.setData([
            "hint": hint,
            "questionText": question.text,
            "source": "gemini",
            "createdAt": FieldValue.serverTimestamp()
        ]) { error in
            if let error = error {
                print("Hint store write error: \(error)")
            }
        }
    }

    // Firestore document IDs cannot contain "/", so we use a hash of the question
    private static func documentID(for question: Question) -> String {
        let key = HintCache.key(for: question)
        let digest = SHA256.hash(data: Data(key.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
