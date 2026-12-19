//
//  QuizModels.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

import Foundation

enum QuizSubject: String, CaseIterable, Identifiable {
    case logic = "Logic"
    case science = "Science"
    case other = "Other"

    var id: String { rawValue }
}

struct QuizQuestion: Identifiable, Hashable {
    let id = UUID()
    let subject: QuizSubject
    let level: Int               // 1...4
    let text: String
    let options: [String]        // up to four options
    let correctIndex: Int
    let hint: String
    let why: String              // "Why it works"
    let purpose: String          // "Learning with real purpose"
    let topic: String
    var isCustom = false         // true when the host wrote it
}

/// How a simulated player will do: decided once when the match starts.
struct BotPlan {
    var correct: [Bool]          // one per question
    var delays: [Int]            // seconds until they answer, one per question
}

struct RoomPlayer: Identifiable, Equatable {
    let id: UUID
    var name: String
    var isHost: Bool
    var isReady: Bool
    var isYou: Bool
    var isSimulated: Bool
}

enum RoomState { case lobby, running, finished }

struct QuizRoom: Identifiable {
    let id = UUID()
    let code: String
    var subject: QuizSubject
    var ceiling: Int
    var capacity: Int
    var questions: [QuizQuestion]
    var players: [RoomPlayer]
    var state: RoomState = .lobby
    var botPlans: [UUID: BotPlan] = [:]
    var isPublic = false         // listed for Quick play
    var isPractice = false       // solo round, no timer
    var topicName = ""           // the host's own topic name (for the "Other" topic)
    var displayTopic: String { topicName.isEmpty ? subject.rawValue : topicName }

    var lowestLevel: Int { max(1, ceiling - 2) }
    var isFull: Bool { players.count >= capacity }
    var openSeats: Int { max(0, capacity - players.count) }
    var canStart: Bool { players.count >= 2 && players.allSatisfy(\.isReady) }
    var usesCustomQuestions: Bool { !questions.isEmpty && questions.allSatisfy(\.isCustom) }
}

// MARK: - Scoring

struct QuizStanding: Identifiable {
    let id: UUID
    let name: String
    let points: Int
    let isYou: Bool
    let hasAnswered: Bool        // for the current question
    let rank: Int
}

enum QuizScoring {
    static let pointsPerCorrect = 100
    static let secondsPerQuestion = 30

    /// Scores after `completed` questions. If `currentElapsed` is given, the question
    /// being played counts for everyone who has already answered it.
    static func standings(room: QuizRoom,
                          yourAnswers: [UUID: Int],
                          completed: Int,
                          currentElapsed: Int?) -> [QuizStanding] {
        let questions = room.questions

        func isCorrect(_ player: RoomPlayer, _ i: Int) -> Bool {
            if player.isYou {
                return yourAnswers[questions[i].id] == questions[i].correctIndex
            }
            if let plan = room.botPlans[player.id], plan.correct.indices.contains(i) {
                return plan.correct[i]
            }
            return false
        }

        let raw: [(player: RoomPlayer, points: Int, answered: Bool)] = room.players.map { player in
            var points = 0
            for i in 0..<min(completed, questions.count) where isCorrect(player, i) {
                points += pointsPerCorrect
            }

            var answered = false
            if let elapsed = currentElapsed, completed < questions.count {
                if player.isYou {
                    answered = yourAnswers[questions[completed].id] != nil
                } else if let plan = room.botPlans[player.id], plan.delays.indices.contains(completed) {
                    answered = plan.delays[completed] <= elapsed
                }
                if answered && isCorrect(player, completed) { points += pointsPerCorrect }
            }
            return (player, points, answered)
        }

        return raw.map { entry in
            QuizStanding(id: entry.player.id,
                         name: entry.player.name,
                         points: entry.points,
                         isYou: entry.player.isYou,
                         hasAnswered: entry.answered,
                         rank: 1 + raw.filter { $0.points > entry.points }.count)   // ties share a place
        }
        .sorted { ($0.rank, $0.name) < ($1.rank, $1.name) }
    }
}
