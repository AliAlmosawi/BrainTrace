//
//  Tournament.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//

import Foundation
// MARK: - Questions

struct TournamentQuestion: Identifiable, Codable, Hashable {
    var id = UUID()
    var text = ""
    var options = ["", "", ""]
    var correctIndex = 0
    var explanationTitle = ""     // shown after answering: why the answer is right
    var explanation = ""
    var tipTitle = ""             // shown after answering: why the others are wrong
    var tip = ""
}

// MARK: - Tournament

enum TournamentPhase {
    case upcoming, lobbyOpen, live, ended, cancelled
}

struct Tournament: Identifiable, Codable {
    var id = UUID()
    var title: String
    var summary: String
    var sdg: String              // "SDG 9"
    var topic: String            // "Education access"
    var subject: String          // "Logic"
    var minLevel: Int
    var maxLevel: Int
    var secondsPerQuestion: Int
    var capacity: Int
    var participantCount: Int
    var startsAt: Date
    var durationMinutes: Int
    var inviteCode: String
    var isCancelled = false
    var questions: [TournamentQuestion] = []
}

// MARK: - Time and display helpers

extension Tournament {
    var questionCount: Int { questions.count }
    var isFull: Bool { participantCount >= capacity }
    var endsAt: Date { startsAt.addingTimeInterval(Double(durationMinutes) * 60) }
    var lobbyOpensAt: Date { startsAt.addingTimeInterval(-300) }
    var currentPhase: TournamentPhase { phase(at: Date()) }

    /// The phase is worked out from the clock, so nothing has to be updated by hand.
    func phase(at now: Date) -> TournamentPhase {
        if isCancelled { return .cancelled }
        if now >= endsAt { return .ended }
        if now >= startsAt { return .live }
        if now >= lobbyOpensAt { return .lobbyOpen }
        return .upcoming
    }

    var phaseLabel: String {
        switch currentPhase {
        case .upcoming: "Upcoming"
        case .lobbyOpen: "Lobby open"
        case .live: "Live"
        case .ended: "Ended"
        case .cancelled: "Cancelled"
        }
    }

    var startTimeText: String { formatted(startsAt, "HH:mm") }

    var badge: String {
        let time = formatted(startsAt, "HH:mm")
        let calendar = Calendar.current
        if calendar.isDateInToday(startsAt) { return "TODAY · \(time)" }
        if calendar.isDateInTomorrow(startsAt) { return "TOMORROW · \(time)" }
        return "\(formatted(startsAt, "EEE, d MMM").uppercased()) · \(time)"
    }

    var badgeStyle: BadgeStyle {
        let calendar = Calendar.current
        return calendar.isDateInToday(startsAt) || calendar.isDateInTomorrow(startsAt) ? .mint : .lavender
    }

    var details: String {
        joined([sdg, topic, "\(participantCount) joined", "Free"])
    }

    var featuredSummary: String { joined([sdg, summary]) }

    /// "SDG 4 · Education" without stray dots when a part is empty.
    private func joined(_ parts: [String]) -> String {
        parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var featuredDetails: String {
        "\(participantCount) learners · \(questionCount) questions · Levels \(minLevel)–\(maxLevel)"
    }

    var scheduleLine: String {
        let range = "\(formatted(startsAt, "HH:mm"))–\(formatted(endsAt, "HH:mm"))"
        let day = formatted(startsAt, "EEE d MMM")
        return Calendar.current.isDateInToday(startsAt) ? "Today, \(day), \(range)" : "\(day), \(range)"
    }

    var lobbyOpensText: String {
        "Lobby opens at \(formatted(lobbyOpensAt, "HH:mm"))"
    }

    private func formatted(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

// MARK: - Player progress, notices and results

struct Attempt: Codable {
    var answers: [UUID: Int] = [:]   // question id -> chosen option (-1 = time ran out)
    var currentIndex = 0
    var isFinished = false
    /// When each question was first shown, so leaving and coming back doesn't reset its timer.
    var questionStartedAt: [UUID: Date]? = nil

    func correctCount(in questions: [TournamentQuestion]) -> Int {
        questions.filter { answers[$0.id] == $0.correctIndex }.count
    }
}

struct TournamentNotice: Identifiable, Codable {
    var id = UUID()
    var tournamentTitle: String
    var message: String
    var date = Date()
    var seen = false
}

struct Standing: Identifiable {
    let id = UUID()
    let name: String
    let correct: Int
    let rank: Int
    let isYou: Bool
    var points: Int { correct * 100 }
}

struct ScoreBucket: Identifiable {
    let correct: Int
    let learners: Int
    var id: Int { correct }
}

struct TournamentResults {
    var standings: [Standing] = []            // best first
    var totalQuestions = 0
    var accuracyPerQuestion: [Double] = []    // 0...1, one value per question
    var scoreBuckets: [ScoreBucket] = []
    var averageCorrect = 0.0

    var learnerCount: Int { standings.count }
    var you: Standing? { standings.first { $0.isYou } }
}

// MARK: - Building results from real answers

extension TournamentResults {
    /// Standings and chart data from the learners who actually finished.
    /// Integration: replaces the simulated learners in DemoMode.swift.
    static func build(for tournament: Tournament,
                      learners: [(name: String, attempt: Attempt, isYou: Bool)]) -> TournamentResults {
        let questions = tournament.questions
        let total = questions.count
        guard total > 0, !learners.isEmpty else { return TournamentResults(totalQuestions: total) }

        let flags = learners.map { learner in questions.map { learner.attempt.answers[$0.id] == $0.correctIndex } }
        let corrects = flags.map { $0.filter { $0 }.count }

        let standings: [Standing] = learners.enumerated().map { index, learner in
            let correct = corrects[index]
            let rank = 1 + corrects.filter { $0 > correct }.count   // ties share a place
            return Standing(name: learner.name, correct: correct, rank: rank, isYou: learner.isYou)
        }
        .sorted { ($0.rank, $0.name) < ($1.rank, $1.name) }

        let accuracy: [Double] = (0..<total).map { q in
            Double(flags.filter { $0[q] }.count) / Double(learners.count)
        }

        let buckets = (0...total).map { c in
            ScoreBucket(correct: c, learners: corrects.filter { $0 == c }.count)
        }

        return TournamentResults(standings: standings,
                                 totalQuestions: total,
                                 accuracyPerQuestion: accuracy,
                                 scoreBuckets: buckets,
                                 averageCorrect: Double(corrects.reduce(0, +)) / Double(corrects.count))
    }
}

extension Tournament {
    /// Maps the tournament's subject onto the four mastery subjects (Feature 10).
    var quizSubject: QuizSubject { QuizSubject(rawValue: subject) ?? .logic }

    /// Middle of the level range, on the 1–4 difficulty scale used by match history.
    var difficultyLevel: Int { min(4, max(1, (minLevel + maxLevel) / 2)) }
}
