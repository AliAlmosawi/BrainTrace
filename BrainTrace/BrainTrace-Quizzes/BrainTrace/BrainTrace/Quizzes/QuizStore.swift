//
//  QuizStore.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

import SwiftUI
import Combine

enum QuizError: LocalizedError {
    case invalidCode, notFound, full, started

    var errorDescription: String? {
        switch self {
        case .invalidCode: "Room codes have 6 characters."
        case .notFound: "No room with that code. Check it with your host."
        case .full: "That room is full."
        case .started: "That match has already started."
        }
    }
}

@MainActor
final class QuizStore: ObservableObject {
    /// Questions the host is writing for a room they're about to create.
    @Published var draftQuestions: [QuizQuestion] = []
    @Published private(set) var rooms: [String: QuizRoom] = [:]
    @Published private(set) var currentCode: String?
    @Published private(set) var answers: [UUID: Int] = [:]    // your answers: question id -> option

    let youID = UUID()

    init() {
        QuizSimulation.seedDemoRoom(in: self)    // DEMO: a ready-made room to join
    }

    var room: QuizRoom? { currentCode.flatMap { rooms[$0] } }
    var isHost: Bool { room?.players.first { $0.isYou }?.isHost ?? false }

    nonisolated static func cleanCode(_ text: String) -> String {
        String(text.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(6))
    }

    // MARK: Room changes (also used by QuizSimulation)

    func updateRoom(_ code: String, _ change: (inout QuizRoom) -> Void) {
        guard var r = rooms[code] else { return }
        change(&r)
        rooms[code] = r
    }

    func insertRoom(_ room: QuizRoom) {
        rooms[room.code] = room
    }

    // MARK: Creating and joining

    @discardableResult
    func createRoom(subject: QuizSubject, ceiling: Int, capacity: Int, questions: [QuizQuestion],
                    topicName: String = "") -> String {
        leaveRoom()                       // one room at a time
        let code = makeCode()
        let host = RoomPlayer(id: youID, name: "You", isHost: true, isReady: true,
                              isYou: true, isSimulated: false)
        var room = QuizRoom(code: code, subject: subject, ceiling: ceiling,
                            capacity: capacity, questions: questions, players: [host])
        room.topicName = topicName
        insertRoom(room)
        currentCode = code
        answers = [:]
        QuizSimulation.scheduleFriends(for: code, in: self)    // DEMO: friends join shortly
        return code
    }

    func joinRoom(code rawCode: String) throws {
        let code = Self.cleanCode(rawCode)
        guard code.count == 6 else { throw QuizError.invalidCode }

        QuizSimulation.refreshDemoRoomIfNeeded(code: code, in: self)
        guard let room = rooms[code] else { throw QuizError.notFound }

        if room.players.contains(where: \.isYou) {
            currentCode = code
            return
        }
        guard room.state == .lobby else { throw QuizError.started }
        guard !room.isFull else { throw QuizError.full }

        leaveRoom()
        updateRoom(code) { r in
            r.players.append(RoomPlayer(id: youID, name: "You", isHost: false, isReady: false,
                                        isYou: true, isSimulated: false))
        }
        currentCode = code
        answers = [:]
    }
    
    /// Joins an open public room for the topic (simulated rooms for now).
    func quickPlay(subject: QuizSubject) throws {
        let code = QuizSimulation.openPublicRoom(for: subject, in: self)
        try joinRoom(code: code)
    }

    /// A solo round: no lobby, no timer, you start playing straight away.
    func startPractice(subject: QuizSubject) {
        leaveRoom()
        let code = makeCode()
        let you = RoomPlayer(id: youID, name: "You", isHost: true, isReady: true,
                             isYou: true, isSimulated: false)
        var room = QuizRoom(code: code, subject: subject, ceiling: 3, capacity: 1,
                            questions: QuizBank.pick(subject: subject, ceiling: 3, count: 10),
                            players: [you])
        room.isPractice = true
        room.state = .running
        insertRoom(room)
        currentCode = code
        answers = [:]
    }

    /// With only one real person on this device, leaving closes the room.
    /// With a database, only the host leaving would close it.
    func leaveRoom() {
        if let code = currentCode { rooms[code] = nil }
        currentCode = nil
        answers = [:]
    }

    // MARK: Lobby and match

    func setReady(_ ready: Bool) {
        guard let code = currentCode else { return }
        updateRoom(code) { r in
            if let i = r.players.firstIndex(where: \.isYou) { r.players[i].isReady = ready }
        }
        QuizSimulation.hostReactsToReady(code: code, in: self)   // DEMO: a simulated host starts the match
    }

    func startMatchAsHost() {
        guard let code = currentCode, isHost else { return }
        startMatch(code: code)
    }

    func startMatch(code: String) {
        guard let room = rooms[code], room.state == .lobby, room.canStart else { return }
        updateRoom(code) { r in
            r.botPlans = QuizSimulation.makePlans(for: r)
            r.state = .running
        }
        answers = [:]
    }

    func lockAnswer(_ question: QuizQuestion, choice: Int) {
        answers[question.id] = choice          // -1 means time ran out
    }

    func finishMatch() {
        guard let code = currentCode else { return }
        updateRoom(code) { $0.state = .finished }
    }

    // MARK: Helpers

    private func makeCode() -> String {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        while true {
            let code = String((0..<6).map { _ in alphabet.randomElement()! })
            if rooms[code] == nil { return code }
        }
    }
}
