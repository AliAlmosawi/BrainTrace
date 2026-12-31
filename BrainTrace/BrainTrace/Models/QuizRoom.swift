//
//  QuizRoom.swift
//  BrainTrace
//
//  Feature 3 · Create & Join Quiz Room (Sayed Ali).
//  A room lives in Firestore at rooms/{inviteCode}, so friends on their own
//  phones can join with the code and see each other in the lobby live.
//
//  Document layout:
//    code, hostID, subject, subjectName ("Others" quizzes), ceiling, capacity, inviteOnly, secondsPerQuestion,
//    status ("lobby" | "playing" | "closed"), createdAt, startedAt,
//    questions: [{ text, options, correctIndex, explanation, hint, level }],
//    players:   { uid: { name, avatar, isHost, ready, joinedAt, answers, finished,
//                        tbVote, tbChoices, tbTimes,      (tb… = Tie Breaker, Feature 9)
//                        nextRoom } }                     ("Play again", Feature 5)
//
//  Each player only ever writes their own entry in `players`, and only the host
//  changes the room's status.
//

import Foundation
import FirebaseFirestore

enum RoomStatus: String {
    case lobby, playing, closed
}

/// One question, copied into the room so every player gets the same set.
struct RoomQuestion: Identifiable, Hashable {
    let id: Int                 // position in the match, 0-based
    let text: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
    let hint: String
    let level: Int              // 1–4, same scale as Difficulty
    /// The question's key in QuestionPool, so a report can point back to it.
    let key: String

    init(id: Int, from question: PooledQuestion) {
        self.id = id
        text = question.text
        options = question.options
        correctIndex = question.correctIndex
        explanation = question.explanation
        hint = question.hint
        level = question.level
        key = question.key
    }

    init?(id: Int, data: [String: Any]) {
        guard let text = data["text"] as? String,
              let options = data["options"] as? [String],
              let correctIndex = data["correctIndex"] as? Int else { return nil }
        self.id = id
        self.text = text
        self.options = options
        self.correctIndex = correctIndex
        explanation = data["explanation"] as? String ?? ""
        hint = data["hint"] as? String ?? ""
        level = data["level"] as? Int ?? 2
        key = data["key"] as? String ?? QuestionKey.make(text)
    }

    var firestoreData: [String: Any] {
        ["text": text, "options": options, "correctIndex": correctIndex,
         "explanation": explanation, "hint": hint, "level": level, "key": key]
    }
}

struct RoomPlayer: Identifiable, Hashable {
    let id: String              // Firebase uid
    let name: String
    let avatar: AvatarStyle?
    let isHost: Bool
    let ready: Bool
    let joinedAt: Date
    /// Chosen option for each question answered so far (-1 = time ran out).
    let answers: [Int]
    let finished: Bool
    /// Tie Breaker (#9): this player's choice on the Extra Chance offer, if they made one.
    let tieBreakerVote: TieBreakerRoomLink.Vote?
    /// Tie Breaker (#9): this player's sudden-death answers, one per round.
    let tieBreakerAnswers: [RoundAnswer]
    /// Feature 5 "Play again": the code of the next room this player opened, if any.
    let nextRoom: String?

    init(id: String, data: [String: Any]) {
        self.id = id
        name = data["name"] as? String ?? "Player"
        avatar = (data["avatar"] as? String).flatMap { AvatarCoding.decode($0) }
        isHost = data["isHost"] as? Bool ?? false
        ready = data["ready"] as? Bool ?? false
        joinedAt = (data["joinedAt"] as? Timestamp)?.dateValue() ?? .distantPast
        answers = data["answers"] as? [Int] ?? []
        finished = data["finished"] as? Bool ?? false
        tieBreakerVote = (data["tbVote"] as? String).flatMap { TieBreakerRoomLink.Vote(rawValue: $0) }
        // Stored as two lists: the chosen option (-1 = time ran out) and the seconds taken.
        let choices = data["tbChoices"] as? [Int] ?? []
        let times = data["tbTimes"] as? [Double] ?? []
        tieBreakerAnswers = zip(choices, times).map { choice, time in
            RoundAnswer(choice: choice < 0 ? nil : choice, time: time)
        }
        nextRoom = (data["nextRoom"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The entry written when someone creates or joins a room.
    static func newEntry(name: String, avatar: AvatarStyle?, isHost: Bool) -> [String: Any] {
        var entry: [String: Any] = [
            "name": name,
            "isHost": isHost,
            "ready": isHost,            // the host is ready by definition
            "joinedAt": FieldValue.serverTimestamp(),
            "answers": [Int](),
            "finished": false
        ]
        if let avatar, let text = AvatarCoding.encode(avatar) { entry["avatar"] = text }
        return entry
    }

    /// false if every question ran out of time or was never opened.
    var hasAnswered: Bool { answers.contains { $0 >= 0 } }

    func correctCount(in questions: [RoomQuestion]) -> Int {
        zip(answers, questions).filter { $0 == $1.correctIndex }.count
    }

    /// 100 points per correct answer (same scale as tournaments).
    func score(in questions: [RoomQuestion]) -> Int {
        correctCount(in: questions) * 100
    }
}

struct QuizRoom {
    let code: String
    let hostID: String
    let subject: QuizSubject
    /// The typed topic of an "Others" quiz, e.g. "Football" (`subject` is then just a stand-in).
    let customSubject: String?
    let ceiling: Int
    let capacity: Int
    let inviteOnly: Bool
    let secondsPerQuestion: Int
    /// Set when the host plays their own quiz (Feature 12), e.g. "Everyday reasoning".
    let quizTitle: String?
    let status: RoomStatus
    let questions: [RoomQuestion]
    let players: [RoomPlayer]   // host first, then in the order they joined
    let createdAt: Date?
    let startedAt: Date?
    /// The review item of the player's quiz being played (Feature 12), so reports can reach it.
    let quizID: String?

    /// How long new players can join after the room is created. Only joining stops:
    /// players already inside stay, and the match itself has no such limit.
    /// Keep in step with the 5 minutes in firestore.rules.
    static let joinWindow: TimeInterval = 5 * 60
    /// The match has to start within this time, so a forgotten lobby doesn't stay open forever.
    static let lobbyWindow: TimeInterval = 15 * 60

    init?(code: String, data: [String: Any]) {
        guard let hostID = data["hostID"] as? String,
              let statusText = data["status"] as? String,
              let status = RoomStatus(rawValue: statusText) else { return nil }
        self.code = code
        self.hostID = hostID
        self.status = status
        subject = QuizSubject(rawValue: data["subject"] as? String ?? "") ?? .logic
        customSubject = (data["subjectName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        ceiling = data["ceiling"] as? Int ?? 4
        capacity = data["capacity"] as? Int ?? 4
        inviteOnly = data["inviteOnly"] as? Bool ?? true
        secondsPerQuestion = data["secondsPerQuestion"] as? Int ?? 30
        createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
        startedAt = (data["startedAt"] as? Timestamp)?.dateValue()
        quizID = (data["quizID"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        quizTitle = (data["quizTitle"] as? String).flatMap { $0.isEmpty ? nil : $0 }

        let rawQuestions = data["questions"] as? [[String: Any]] ?? []
        questions = rawQuestions.enumerated().compactMap { RoomQuestion(id: $0.offset, data: $0.element) }

        let rawPlayers = data["players"] as? [String: [String: Any]] ?? [:]
        players = rawPlayers.map { RoomPlayer(id: $0.key, data: $0.value) }
            .sorted { ($0.isHost ? 0 : 1, $0.joinedAt) < ($1.isHost ? 0 : 1, $1.joinedAt) }
    }

    func player(_ id: String) -> RoomPlayer? { players.first { $0.id == id } }

    var readyCount: Int { players.filter(\.ready).count }
    var isFull: Bool { players.count >= capacity }

    /// When the invite code stops working.
    var codeClosesAt: Date? { createdAt?.addingTimeInterval(Self.joinWindow) }
    var isCodeOpen: Bool { codeClosesAt.map { $0 > Date() } ?? true }

    /// When an unstarted lobby closes by itself.
    var lobbyClosesAt: Date? { createdAt?.addingTimeInterval(Self.lobbyWindow) }
    /// The host never started the match in time.
    var isLobbyExpired: Bool {
        status != .playing && startedAt == nil && (lobbyClosesAt.map { $0 <= Date() } ?? false)
    }

    /// The latest anyone can still be playing: every question's time, 30 seconds to read each
    /// answer, and a minute to spare. Each phone hands in its own answers at this moment.
    var matchEndsAt: Date? {
        startedAt?.addingTimeInterval(Double(questions.count * (secondsPerQuestion + 30) + 60))
    }
    /// A few seconds later, so answers handed in at the last moment can arrive.
    var resultsDueAt: Date? { matchEndsAt?.addingTimeInterval(10) }
    /// Players who are still "playing" now have closed the app or lost their connection.
    var isTimeUp: Bool { resultsDueAt.map { $0 <= Date() } ?? false }

    var everyoneFinished: Bool { !players.isEmpty && (players.allSatisfy(\.finished) || isTimeUp) }

    /// AI questions made for this room only. They aren't in the game or in anyone's quizzes,
    /// so there's nothing an admin could correct.
    var isAIQuiz: Bool { quizTitle != nil && quizID == nil }

    /// A player's own quiz gives no season points and no win (the author knows the answers).
    var isUnranked: Bool { quizTitle != nil }

    /// What to show as the subject: "Logic", or the typed topic of an "Others" quiz.
    var subjectName: String { customSubject ?? subject.rawValue }

    /// Room setup line, e.g. "Logic · 5 questions · Up to Expert".
    var summary: String {
        if let quizTitle {
            // "AI: Football" already says the subject.
            let subjectPart = quizTitle.localizedCaseInsensitiveContains(subjectName) ? "" : " · \(subjectName)"
            return "\(quizTitle)\(subjectPart) · \(questions.count) questions · Unranked"
        }
        return "\(subject.rawValue) · \(questions.count) questions · Up to \(Difficulty(rawValue: ceiling)?.title ?? "Expert")"
    }

    /// Final places. Equal scores share a place.
    var standings: [RoomStanding] {
        let scored = players.map { (player: $0, score: $0.score(in: questions)) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.player.joinedAt < $1.player.joinedAt }
        return scored.map { item in
            RoomStanding(player: item.player,
                         score: item.score,
                         correct: item.player.correctCount(in: questions),
                         rank: 1 + scored.filter { $0.score > item.score }.count)
        }
    }

    /// Average question level, on the 1–4 scale used by match history.
    var difficultyLevel: Int {
        guard !questions.isEmpty else { return 2 }
        let average = Double(questions.map(\.level).reduce(0, +)) / Double(questions.count)
        return min(4, max(1, Int(average.rounded())))
    }
}

struct RoomStanding: Identifiable {
    let player: RoomPlayer
    let score: Int
    let correct: Int
    let rank: Int
    var id: String { player.id }
}

/// Avatars travel through Firestore as a small JSON string.
enum AvatarCoding {
    static func encode(_ avatar: AvatarStyle) -> String? {
        (try? JSONEncoder().encode(avatar)).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func decode(_ text: String) -> AvatarStyle? {
        try? JSONDecoder().decode(AvatarStyle.self, from: Data(text.utf8))
    }
}
