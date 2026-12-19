//
//  TieBreakerService.swift
//  BrainTrace
//
//  Feature #9 – Tie Breaker
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

/// Supplies tie-breaker questions and the opponent's answers.
/// Sprint 2: sample questions and a simulated opponent.
/// Sprint 3: questions from the group's question bank and the real opponent from the quiz room (#3).
protocol TieBreakerServiceProtocol {
    func questions(for subject: QuizSubject) -> [TieBreakerQuestion]
    func opponentAnswer(to question: TieBreakerQuestion) -> RoundAnswer
    /// Whether the opponent also chooses Extra Chance.
    func opponentAcceptsExtraChance() -> Bool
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

    /// Chance the simulated opponent agrees to play the tie-breaker.
    private let opponentAgreeRate = 0.8

    func opponentAcceptsExtraChance() -> Bool {
        Double.random(in: 0...1) < opponentAgreeRate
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
