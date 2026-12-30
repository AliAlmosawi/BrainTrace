//
//  QuickPlayService.swift
//  BrainTrace
//
//  Feature 2 · Main Dashboard & Navigation (Huzaifa) – Quick play.
//  Matchmaking on top of the quiz rooms from Feature 3 (no extra server needed):
//    1. Look for public rooms (inviteOnly = false) still in the lobby, not full,
//       opened in the last 15 minutes, and join the one closest to your level.
//    2. If there isn't one, open a new public room and wait in its lobby, so the
//       next player who taps Quick play lands in it.
//

import Foundation
import FirebaseCore
import FirebaseFirestore

struct QuickPlayMatch {
    let code: String
    /// true = nobody was waiting, so a new public room was opened and you host it.
    let isNewRoom: Bool
}

enum QuickPlayService {
    /// Lobbies older than this are treated as abandoned.
    private static let maxLobbyAge: TimeInterval = 15 * 60

    /// `subject` is used if a new room has to be opened; `isOpen` skips lobbies in subjects an admin closed.
    static func findMatch(userID: String, name: String, avatar: AvatarStyle?,
                          ceiling: Int, subject: QuizSubject = .logic,
                          isOpen: (QuizSubject) -> Bool = { _ in true }) async throws -> QuickPlayMatch {
        guard FirebaseApp.app() != nil else { throw RoomError.couldNotCreate }

        // Two equality filters only, so no composite index is needed.
        let snapshot = try await Firestore.firestore().collection("rooms")
            .whereField("status", isEqualTo: RoomStatus.lobby.rawValue)
            .whereField("inviteOnly", isEqualTo: false)
            .getDocuments()

        let cutoff = Date().addingTimeInterval(-maxLobbyAge)
        let candidates = snapshot.documents
            .compactMap { document -> (room: QuizRoom, created: Date)? in
                let data = document.data()
                guard let room = QuizRoom(code: document.documentID, data: data),
                      !room.isFull, room.player(userID) == nil, isOpen(room.subject),
                      let created = (data["createdAt"] as? Timestamp)?.dateValue(),
                      created > cutoff else { return nil }
                return (room, created)
            }
            // Closest to your level first, then whoever has waited longest.
            .sorted { a, b in
                let da = abs(a.room.ceiling - ceiling), db = abs(b.room.ceiling - ceiling)
                return da != db ? da < db : a.created < b.created
            }

        // Someone else may fill a room at the same moment, so try the next one.
        for candidate in candidates {
            if let code = try? await RoomService.join(code: candidate.room.code, userID: userID,
                                                      name: name, avatar: avatar) {
                return QuickPlayMatch(code: code, isNewRoom: false)
            }
        }

        var settings = RoomSettings()
        settings.subject = subject
        settings.questionCount = 5
        settings.capacity = 4
        settings.ceiling = min(max(ceiling, 1), 4)
        settings.inviteOnly = false
        let code = try await RoomService.create(settings, hostID: userID, name: name, avatar: avatar)
        return QuickPlayMatch(code: code, isNewRoom: true)
    }
}
