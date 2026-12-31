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
        TieBreakerQuestion(subject: .logic,
                           text: "If it rains, the match is cancelled. The match was not cancelled. What must be true?",
                           options: ["It rained.", "It did not rain.", "It was sunny.", "The match was moved."],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .logic,
                           text: "What comes next: 1, 1, 2, 3, 5, 8, …?",
                           options: ["11", "12", "13", "15"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .logic,
                           text: "Sara is taller than Omar. Omar is taller than Lina. Who is the shortest?",
                           options: ["Sara", "Omar", "Lina", "Can't be known"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .logic,
                           text: "Three machines make 3 toys in 3 minutes. How long do 9 machines take to make 9 toys?",
                           options: ["1 minute", "3 minutes", "9 minutes", "27 minutes"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .science,
                           text: "Which gas do plants take in for photosynthesis?",
                           options: ["Oxygen", "Nitrogen", "Carbon dioxide", "Hydrogen"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .science,
                           text: "What is the hardest natural material?",
                           options: ["Quartz", "Diamond", "Iron", "Granite"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .science,
                           text: "Which part of the cell contains most of its DNA?",
                           options: ["Nucleus", "Ribosome", "Cell membrane", "Vacuole"],
                           correctIndex: 0),
        TieBreakerQuestion(subject: .science,
                           text: "What is the SI unit of force?",
                           options: ["Joule", "Watt", "Pascal", "Newton"],
                           correctIndex: 3),
        TieBreakerQuestion(subject: .science,
                           text: "Which planet has the shortest year?",
                           options: ["Venus", "Mercury", "Mars", "Earth"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .science,
                           text: "What does a pH of 7 mean at 25 °C?",
                           options: ["Acidic", "Alkaline", "Neutral", "Salty"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .history,
                           text: "Which ancient civilisation was centred in Bahrain?",
                           options: ["Dilmun", "Sumer", "Phoenicia", "Nubia"],
                           correctIndex: 0),
        TieBreakerQuestion(subject: .history,
                           text: "In which year did the Berlin Wall fall?",
                           options: ["1979", "1985", "1989", "1991"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .history,
                           text: "Who was the first person to walk on the Moon?",
                           options: ["Yuri Gagarin", "Buzz Aldrin", "Neil Armstrong", "John Glenn"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .history,
                           text: "In which year did the First World War begin?",
                           options: ["1912", "1914", "1916", "1918"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .history,
                           text: "Which city was buried when Vesuvius erupted in AD 79?",
                           options: ["Athens", "Pompeii", "Carthage", "Sparta"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .history,
                           text: "What writing system did the Sumerians develop?",
                           options: ["Cuneiform", "Hieroglyphs", "The Greek alphabet", "Runes"],
                           correctIndex: 0),
        TieBreakerQuestion(subject: .tech,
                           text: "How many bits are in a byte?",
                           options: ["4", "8", "16", "32"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .tech,
                           text: "Which data structure works Last In, First Out?",
                           options: ["Queue", "Stack", "Graph", "Linked list"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .tech,
                           text: "What is binary 1010 in decimal?",
                           options: ["8", "10", "12", "20"],
                           correctIndex: 1),
        TieBreakerQuestion(subject: .tech,
                           text: "Which protocol encrypts web pages?",
                           options: ["HTTP", "FTP", "HTTPS", "SMTP"],
                           correctIndex: 2),
        TieBreakerQuestion(subject: .tech,
                           text: "What does CPU stand for?",
                           options: ["Central Processing Unit", "Computer Power Unit", "Core Program Utility", "Central Program Uploader"],
                           correctIndex: 0),
        TieBreakerQuestion(subject: .tech,
                           text: "Binary search only works if the list is…?",
                           options: ["Short", "Sorted", "Made of numbers", "Free of zeros"],
                           correctIndex: 1),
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
