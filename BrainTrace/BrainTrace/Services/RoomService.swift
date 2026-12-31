//
//  RoomService.swift
//  BrainTrace
//
//  Feature 3 · Create & Join Quiz Room (Sayed Ali).
//  Creating and joining rooms in Firestore, plus `RoomSession`, which keeps one
//  room up to date live while you are in it (lobby, match and results).
//

import Foundation
import Observation
import FirebaseCore
import FirebaseFirestore

enum RoomError: LocalizedError {
    case notSignedIn, notFound, alreadyStarted, full, closed, codeExpired, noQuestions, couldNotCreate
    case other(String)

    var errorDescription: String? {
        switch self {
        case .notSignedIn:    "Log in to create or join a room."
        case .notFound:       "No room has that code. Check it and try again."
        case .alreadyStarted: "That match has already started."
        case .full:           "That room is full."
        case .closed:         "The host closed this room."
        case .codeExpired:    "That code has closed. Codes only work for 5 minutes, so ask the host for a new room."
        case .noQuestions:    "There are no questions for this subject yet."
        case .couldNotCreate: "Couldn't create a room. Please try again."
        case .other(let message): message
        }
    }

    init(_ error: Error) {
        if let roomError = error as? RoomError {
            self = roomError
            return
        }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain {
            switch FirestoreErrorCode.Code(rawValue: nsError.code) {
            case .permissionDenied:
                self = .other("You can't join or create rooms right now.")
            case .unavailable, .deadlineExceeded:
                self = .other("Can't reach the server. Check your internet connection and try again.")
            case .unauthenticated:
                self = .notSignedIn
            default:
                self = .other(error.localizedDescription)
            }
        } else {
            self = .other(error.localizedDescription)
        }
    }
}

/// What the host chose on the Create room screen.
struct RoomSettings {
    var subject: QuizSubject = .logic
    var questionCount = 5
    var capacity = 4
    var ceiling = 4
    var inviteOnly = true
    var secondsPerQuestion = 30
    /// A player's own approved quiz (Feature 12 "Use in a room"); nil = questions from the game.
    var quiz: QuizDraft? = nil
    /// `quiz` was just written by the AI (Feature 6) for this room only, so it has no review item.
    var quizIsFromAI = false
}

enum RoomService {
    private static var rooms: CollectionReference { Firestore.firestore().collection("rooms") }

    // MARK: Questions

    // Questions come from QuestionPool: the built-in Logic questions plus every
    // question an admin approved (AI questions and fixed reports, Feature 14).

    /// The shortest match a room can have.
    static let minimumQuestions = 3

    /// A subject is playable once it has enough questions for the shortest match.
    static func hasQuestions(for subject: QuizSubject) -> Bool {
        maxQuestions(for: subject) >= minimumQuestions
    }

    /// Longest match the questions for this subject can fill.
    static func maxQuestions(for subject: QuizSubject) -> Int {
        QuestionPool.shared.questions(for: subject).count
    }

    /// Picks questions at or below the room's ceiling first, topping up with
    /// the easiest remaining ones if there aren't enough.
    static func pickQuestions(subject: QuizSubject, count: Int, ceiling: Int) -> [RoomQuestion] {
        let pool = QuestionPool.shared.questions(for: subject).shuffled()
        let inRange = pool.filter { $0.level <= ceiling }
        let rest = pool.filter { $0.level > ceiling }
            .sorted { $0.level < $1.level }
        let chosen = Array((inRange + rest).prefix(count))
            .sorted { $0.level < $1.level }   // warm up, then get harder
        return chosen.enumerated().map { RoomQuestion(id: $0.offset, from: $0.element) }
    }

    /// The complete questions of a player's quiz, in the order they wrote them.
    static func quizQuestions(_ quiz: QuizDraft) -> [RoomQuestion] {
        quiz.questions.filter(\.isComplete).enumerated().compactMap { index, question in
            RoomQuestion(id: index, data: ["text": question.text, "options": question.options,
                                           "correctIndex": question.correctIndex,
                                           "explanation": question.explanation,
                                           "hint": "", "level": quiz.level])
        }
    }

    // MARK: Create and join

    /// Creates a room with a fresh invite code and returns the code.
    /// `questions` and `quizTitle` are only set by "Play again", to reuse a quiz's questions.
    static func create(_ settings: RoomSettings, hostID: String, name: String,
                       avatar: AvatarStyle?, questions fixedQuestions: [RoomQuestion]? = nil,
                       quizTitle fixedTitle: String? = nil, quizID fixedQuizID: String? = nil) async throws -> String {
        guard FirebaseApp.app() != nil else { throw RoomError.couldNotCreate }
        let questions: [RoomQuestion]
        if let fixedQuestions {
            questions = fixedQuestions
        } else if let quiz = settings.quiz {
            questions = quizQuestions(quiz)
        } else {
            await QuestionPool.shared.refresh()     // include questions approved a moment ago
            guard hasQuestions(for: settings.subject) else { throw RoomError.noQuestions }
            questions = pickQuestions(subject: settings.subject, count: settings.questionCount,
                                      ceiling: settings.ceiling)
        }
        guard !questions.isEmpty else { throw RoomError.noQuestions }

        // Try a few codes in case one is already taken.
        for _ in 0..<5 {
            let code = makeInviteCode()
            let ref = rooms.document(code)
            if try await ref.getDocument().exists { continue }

            try await ref.setData([
                "code": code,
                "hostID": hostID,
                "subject": settings.subject.rawValue,
                "ceiling": settings.ceiling,
                "capacity": settings.capacity,
                "inviteOnly": settings.inviteOnly,
                "secondsPerQuestion": settings.secondsPerQuestion,
                "status": RoomStatus.lobby.rawValue,
                "createdAt": FieldValue.serverTimestamp(),
                "questions": questions.map(\.firestoreData),
                "quizTitle": fixedTitle ?? settings.quiz?.displayTitle ?? "",
                "quizID": fixedQuizID ?? (settings.quizIsFromAI ? nil : settings.quiz?.id.uuidString) ?? "",
                "players": [hostID: RoomPlayer.newEntry(name: name, avatar: avatar, isHost: true)]
            ])
            return code
        }
        throw RoomError.couldNotCreate
    }

    /// Feature 5 "Play again": a new room with the same setup as `room`.
    /// A player's own quiz is played again with the same questions; otherwise new
    /// questions are picked, so the rematch isn't a repeat.
    static func createRematch(of room: QuizRoom, hostID: String, name: String,
                              avatar: AvatarStyle?) async throws -> String {
        var settings = RoomSettings()
        settings.subject = room.subject
        settings.questionCount = room.questions.count
        settings.capacity = room.capacity
        settings.ceiling = room.ceiling
        settings.inviteOnly = room.inviteOnly
        settings.secondsPerQuestion = room.secondsPerQuestion
        return try await create(settings, hostID: hostID, name: name, avatar: avatar,
                                questions: room.quizTitle == nil ? nil : room.questions,
                                quizTitle: room.quizTitle, quizID: room.quizID)
    }

    /// Adds you to a room's lobby. Returns the cleaned-up code.
    static func join(code rawCode: String, userID: String, name: String,
                     avatar: AvatarStyle?) async throws -> String {
        let code = normalize(rawCode)
        guard code.count == 6 else { throw RoomError.notFound }

        let ref = rooms.document(code)
        let snapshot = try await ref.getDocument()
        guard let data = snapshot.data(), let room = QuizRoom(code: code, data: data) else {
            throw RoomError.notFound
        }
        if room.player(userID) != nil { return code }   // already in: just reopen it

        switch room.status {
        case .closed:  throw RoomError.closed
        case .playing: throw RoomError.alreadyStarted
        case .lobby:   break
        }
        guard room.isCodeOpen else { throw RoomError.codeExpired }
        guard !room.isFull else { throw RoomError.full }

        do {
            try await ref.updateData([
                "players.\(userID)": RoomPlayer.newEntry(name: name, avatar: avatar, isHost: false)
            ])
        } catch {
            // The code may have closed while the request was on its way.
            throw room.isCodeOpen ? error : RoomError.codeExpired
        }
        return code
    }

    /// "bt 7k2p" → "BT7K2P"
    static func normalize(_ code: String) -> String {
        code.uppercased().filter { $0.isLetter || $0.isNumber }
    }

    /// e.g. "BT7K2P" (no 0/O or 1/I, so it's easy to read out loud).
    static func makeInviteCode() -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return "BT" + String((0..<4).map { _ in characters.randomElement() ?? "A" })
    }
}

/// Keeps one room in sync while you're in it, and sends your actions to Firestore.
@Observable
final class RoomSession {
    let code: String
    let userID: String

    private(set) var room: QuizRoom?
    private(set) var errorMessage: String?
    /// The room was deleted, or the host closed it before the match.
    private(set) var isGone = false

    @ObservationIgnored private var listener: ListenerRegistration?
    private var ref: DocumentReference { Firestore.firestore().collection("rooms").document(code) }

    init(code: String, userID: String) {
        self.code = code
        self.userID = userID
    }

    // MARK: Live updates

    func startListening() {
        guard listener == nil, FirebaseApp.app() != nil else { return }
        // Firestore calls this on the main queue.
        listener = ref.addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                self?.apply(snapshot: snapshot, error: error)
            }
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    private func apply(snapshot: DocumentSnapshot?, error: Error?) {
        if let error {
            errorMessage = RoomError(error).localizedDescription
            return
        }
        guard let snapshot, let data = snapshot.data(),
              let room = QuizRoom(code: code, data: data) else {
            isGone = true
            return
        }
        self.room = room
        // Closed before you finished, or you were removed from the lobby.
        isGone = room.status == .closed || (room.status == .lobby && room.player(userID) == nil)
    }

    // MARK: Values for the screens

    var me: RoomPlayer? { room?.player(userID) }
    var isHost: Bool { room?.hostID == userID }

    /// The host can start once at least 2 players (the host counts) are ready.
    var canStart: Bool {
        guard let room, isHost, room.status == .lobby, !room.isLobbyExpired else { return false }
        return room.readyCount >= 2
    }

    // MARK: Actions

    func setReady(_ ready: Bool) async {
        await send(["players.\(userID).ready": ready])
    }

    func startMatch() async {
        guard canStart else { return }
        await send(["status": RoomStatus.playing.rawValue,
                    "startedAt": FieldValue.serverTimestamp()])
    }

    /// Saves your answers so far. Only your own entry is written.
    func saveAnswers(_ answers: [Int]) async {
        await send(["players.\(userID).answers": answers])
    }

    func finish() async {
        await send(["players.\(userID).finished": true])
    }

    /// Host only: once everyone has finished, the room is closed so it doesn't stay
    /// "playing" in Firestore forever. Results, tie-breaker and rematch still work.
    func closeAfterMatch() async {
        guard isHost, let room, room.status == .playing, room.everyoneFinished else { return }
        await send(["status": RoomStatus.closed.rawValue,
                    "closedAt": FieldValue.serverTimestamp()])
    }

    /// Host only: a lobby nobody started in time is closed.
    func closeExpiredLobby() async {
        guard isHost, let room, room.status == .lobby, room.isLobbyExpired else { return }
        await send(["status": RoomStatus.closed.rawValue])
    }

    // MARK: Play again (Feature 5)

    /// Tells the others in this room where your rematch is. Written in your own entry.
    func announceNextRoom(_ code: String) async {
        await send(["players.\(userID).nextRoom": code])
    }

    // MARK: Tie Breaker (Feature 9)

    /// Your choice on the Extra Chance offer, or that you left the tie-breaker.
    func sendTieBreakerVote(_ vote: TieBreakerRoomLink.Vote) async {
        await send(["players.\(userID).tbVote": vote.rawValue])
    }

    /// All your sudden-death answers so far. Both lists are written together, so they always match.
    func sendTieBreakerAnswers(_ answers: [RoundAnswer]) async {
        await send(["players.\(userID).tbChoices": answers.map { $0.choice ?? -1 },
                    "players.\(userID).tbTimes": answers.map(\.time)])
    }

    /// Lobby: leave the room (the host closes it for everyone).
    /// During the match: stop playing; unanswered questions score zero.
    func leave() async {
        guard let room else { return }
        switch room.status {
        case .lobby:
            if isHost {
                await send(["status": RoomStatus.closed.rawValue])
            } else {
                await send(["players.\(userID)": FieldValue.delete()])
            }
        case .playing:
            await finish()
        case .closed:
            break
        }
    }

    private func send(_ fields: [AnyHashable: Any]) async {
        do {
            try await ref.updateData(fields)
            errorMessage = nil
        } catch {
            errorMessage = RoomError(error).localizedDescription
        }
    }
}
