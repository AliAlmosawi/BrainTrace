//
//  TieBreakerService.swift
//  BrainTrace
//
//  Feature #9 – Tie Breaker
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

/// Supplies tie-breaker questions and the opponent's answers.
/// Testing-mode rehearsal: a simulated opponent. In a quiz room (#3) the real opponent's
/// answers come through the room instead (TieBreakerRoomLink), and both phones use
/// `questions(for:seed:)` so they get the same questions in the same order.
protocol TieBreakerServiceProtocol {
    func questions(for subject: QuizSubject) -> [TieBreakerQuestion]
    func opponentAnswer(to question: TieBreakerQuestion) -> RoundAnswer
}

final class TieBreakerService: TieBreakerServiceProtocol {

    /// Chance the simulated opponent answers correctly.
    private let opponentAccuracy = 0.6

    func questions(for subject: QuizSubject) -> [TieBreakerQuestion] {
        let matching = Self.questionBank.filter { $0.subject == subject }
        let others = Self.questionBank.filter { $0.subject != subject }
        // Questions from the match's subject first, then the rest as backup.
        return matching.shuffled() + others.shuffled()
    }

    /// Integration (#3): the same questions in the same order on every phone in a room.
    /// The order comes from the room code, so no extra data has to be shared.
    func questions(for subject: QuizSubject, seed: String) -> [TieBreakerQuestion] {
        var generator = SeededGenerator(seed: seed)
        let matching = Self.questionBank.filter { $0.subject == subject }
        let others = Self.questionBank.filter { $0.subject != subject }
        return matching.shuffled(using: &generator) + others.shuffled(using: &generator)
    }

    func opponentAnswer(to question: TieBreakerQuestion) -> RoundAnswer {
        let time = Double.random(in: 3...(TieBreakerRules.timeLimit + 3))
        guard time < TieBreakerRules.timeLimit else {
            return RoundAnswer(choice: nil, time: TieBreakerRules.timeLimit)   // ran out of time
        }
        if Double.random(in: 0...1) < opponentAccuracy {
            return RoundAnswer(choice: question.correctIndex, time: time)
        }
        let wrongChoices = question.options.indices.filter { $0 != question.correctIndex }
        return RoundAnswer(choice: wrongChoices.randomElement(), time: time)
    }

    private static let questionBank: [TieBreakerQuestion] = [
        TieBreakerQuestion(subject: .logic,
                           text: "All sensors are devices. No devices are offline. Which must be true?",
                           options: ["No sensors are offline.", "Every device is a sensor.", "Some sensors are offline.", "All online things are sensors."],
                           correctIndex: 0),
        TieBreakerQuestion(subject: .logic,
                           text: "All Blips are Zaps, and all Zaps are Mips. Which must be true?",
                           options: ["All Mips are Blips", "All Blips are Mips", "No Blips are Mips", "All Zaps are Blips"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .logic,
                           text: "What comes next: 2, 6, 12, 20, 30, …?",
                           options: ["40", "42", "44", "36"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .logic,
                           text: "A clock shows 3:15. What is the angle between the hands?",
                           options: ["0°", "7.5°", "15°", "90°"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .science,
                           text: "Which particle has no electric charge?",
                           options: ["Proton", "Electron", "Neutron", "Ion"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .science,
                           text: "What is the chemical symbol for sodium?",
                           options: ["S", "So", "Na", "Sd"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .history,
                           text: "In which year did Bahrain become independent?",
                           options: ["1961", "1971", "1981", "1951"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .history,
                           text: "Which empire built Machu Picchu?",
                           options: ["Aztec", "Maya", "Inca", "Olmec"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .tech,
                           text: "Which data structure works First In, First Out?",
                           options: ["Stack", "Queue", "Tree", "Graph"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .tech,
                           text: "In Swift, which keyword declares a constant?",
                           options: ["var", "const", "let", "static"],
                           correctIndex: 2),
    ]
}

/// A random number generator that gives the same numbers for the same seed on every device.
/// (`String.hashValue` changes on every launch, so the seed is hashed with FNV-1a instead.)
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: String) {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        state = hash
    }

    /// SplitMix64
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}
