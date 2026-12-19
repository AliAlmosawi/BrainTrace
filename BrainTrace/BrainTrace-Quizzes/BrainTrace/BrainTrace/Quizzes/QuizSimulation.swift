//
//  QuizSimulation.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

// ============================================================
// DEMO: delete this file when real multiplayer exists.
// It only creates simulated players. Then remove the calls to
// `QuizSimulation` in QuizStore.swift (init, createRoom, joinRoom,
// setReady, startMatch) and the demo button in RoomLobbyView.
// ============================================================

import Foundation

@MainActor
enum QuizSimulation {
    static let demoCode = "BT7K2P"
    static let friendNames = ["Maya", "Jules", "Omar", "Lina", "Tariq", "Hana", "Yusuf", "Mira"]

    /// A room hosted by someone else, so you can try joining with a code.
    static func seedDemoRoom(in store: QuizStore) {
        let players = [
            RoomPlayer(id: UUID(), name: "Ari K.", isHost: true, isReady: true, isYou: false, isSimulated: true),
            RoomPlayer(id: UUID(), name: "Maya", isHost: false, isReady: true, isYou: false, isSimulated: true),
            RoomPlayer(id: UUID(), name: "Jules", isHost: false, isReady: true, isYou: false, isSimulated: true)
        ]
        store.insertRoom(QuizRoom(code: demoCode, subject: .logic, ceiling: 4, capacity: 4,
                                  questions: QuizBank.pick(subject: .logic, ceiling: 4, count: 10),
                                  players: players))
    }

    /// If the demo room was used up (or closed), make a fresh one.
    static func refreshDemoRoomIfNeeded(code: String, in store: QuizStore) {
        guard code == demoCode else { return }
        if store.rooms[demoCode]?.state != .lobby { seedDemoRoom(in: store) }
    }

    /// Friends join a room you created, a couple of seconds apart.
    static func scheduleFriends(for code: String, in store: QuizStore) {
        Task { @MainActor in
            for _ in 0..<2 {
                try? await Task.sleep(for: .seconds(2))
                addFriend(to: code, in: store)
            }
        }
    }

    static func addFriend(to code: String, in store: QuizStore) {
        guard let room = store.rooms[code], room.state == .lobby, !room.isFull else { return }
        let used = Set(room.players.map(\.name))
        guard let name = friendNames.first(where: { !used.contains($0) }) else { return }
        store.updateRoom(code) { r in
            r.players.append(RoomPlayer(id: UUID(), name: name, isHost: false, isReady: true,
                                        isYou: false, isSimulated: true))
        }
    }

    /// When a simulated host sees everyone is ready, they start the match after 3 seconds.
    static func hostReactsToReady(code: String, in store: QuizStore) {
        guard let room = store.rooms[code],
              room.state == .lobby,
              room.players.first(where: \.isHost)?.isSimulated == true,
              room.canStart else { return }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard let latest = store.rooms[code], latest.state == .lobby, latest.canStart else { return }
            store.startMatch(code: code)
        }
    }

    /// Decides in advance how each simulated player will do.
    static func makePlans(for room: QuizRoom) -> [UUID: BotPlan] {
        var plans: [UUID: BotPlan] = [:]
        for player in room.players where player.isSimulated {
            let skill = Double.random(in: 0.55...0.9)
            let correct = room.questions.map { q in
                Double.random(in: 0...1) < skill - 0.06 * Double(q.level - 1)
            }
            let delays = room.questions.map { _ in Int.random(in: 3...15) }
            plans[player.id] = BotPlan(correct: correct, delays: delays)
        }
        return plans
    }
    /// An open room for Quick play: reuses one that is still waiting, or creates one.
    static func openPublicRoom(for subject: QuizSubject, in store: QuizStore) -> String {
        if let existing = store.rooms.values.first(where: {
            $0.isPublic && $0.subject == subject && $0.state == .lobby
                && !$0.isFull && !$0.players.contains(where: \.isYou)
        }) {
            return existing.code
        }
        return seedPublicRoom(subject: subject, in: store)
    }

    private static func seedPublicRoom(subject: QuizSubject, in store: QuizStore) -> String {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        var code = ""
        repeat {
            code = String((0..<6).map { _ in alphabet.randomElement()! })
        } while store.rooms[code] != nil

        let hostName = ["Sam", "Lina", "Omar", "Hana", "Tariq"].randomElement() ?? "Sam"
        let otherName = ["Maya", "Jules", "Yusuf", "Mira"].randomElement() ?? "Maya"
        let players = [
            RoomPlayer(id: UUID(), name: hostName, isHost: true, isReady: true, isYou: false, isSimulated: true),
            RoomPlayer(id: UUID(), name: otherName, isHost: false, isReady: true, isYou: false, isSimulated: true)
        ]

        var room = QuizRoom(code: code, subject: subject, ceiling: 3, capacity: 4,
                            questions: QuizBank.pick(subject: subject, ceiling: 3, count: 10),
                            players: players)
        room.isPublic = true
        store.insertRoom(room)
        return code
    }
}
