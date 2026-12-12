//
//  Tournament.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//  Integrated from the Tournaments feature branch.
//

import Foundation

enum TournamentStatus: String, Codable {
    case published, live, completed, cancelled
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
    var questionCount: Int
    var secondsPerQuestion: Int
    var capacity: Int
    var participantCount: Int
    var startsAt: Date
    var durationMinutes: Int
    var status: TournamentStatus
    var inviteCode: String
}

/// How a date badge is highlighted: `soon` (today / tomorrow) or `later`.
enum BadgeStyle {
    case soon, later
}

// MARK: - Display helpers used by the screens

extension Tournament {
    var isFull: Bool { participantCount >= capacity }

    var badge: String {
        let time = formatted(startsAt, "HH:mm")
        let calendar = Calendar.current
        if calendar.isDateInToday(startsAt) { return "TODAY · \(time)" }
        if calendar.isDateInTomorrow(startsAt) { return "TOMORROW · \(time)" }
        return "\(formatted(startsAt, "EEE, d MMM").uppercased()) · \(time)"
    }

    var badgeStyle: BadgeStyle {
        let calendar = Calendar.current
        return calendar.isDateInToday(startsAt) || calendar.isDateInTomorrow(startsAt) ? .soon : .later
    }

    var details: String {
        "\(sdg) · \(topic) · \(participantCount) joined · Free"
    }

    var featuredSummary: String { "\(sdg) · \(summary)" }

    var featuredDetails: String {
        "\(participantCount) learners · \(questionCount) questions · Levels \(minLevel)–\(maxLevel)"
    }

    var scheduleLine: String {
        let end = startsAt.addingTimeInterval(Double(durationMinutes) * 60)
        let range = "\(formatted(startsAt, "HH:mm"))–\(formatted(end, "HH:mm"))"
        let day = formatted(startsAt, "EEE d MMM")
        return Calendar.current.isDateInToday(startsAt) ? "Today, \(day), \(range)" : "\(day), \(range)"
    }

    var lobbyOpensText: String {
        "Lobby opens at \(formatted(startsAt.addingTimeInterval(-300), "HH:mm"))"
    }

    private func formatted(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

// MARK: - Demo data (used to seed the store on first launch)

extension Tournament {
    static func demoSamples() -> [Tournament] {
        func hours(_ h: Double) -> Date { Date().addingTimeInterval(h * 3600) }

        return [
            Tournament(title: "Build a better tomorrow",
                       summary: "Reason through clean energy, resilient systems and responsible innovation.",
                       sdg: "SDG 9", topic: "Industry and innovation", subject: "Logic",
                       minLevel: 2, maxLevel: 4, questionCount: 20, secondsPerQuestion: 30,
                       capacity: 200, participantCount: 128, startsAt: hours(2),
                       durationMinutes: 20, status: .published, inviteCode: "BTBUILD"),
            Tournament(title: "Learning without limits",
                       summary: "Questions on access to quality education.",
                       sdg: "SDG 4", topic: "Education access", subject: "Science",
                       minLevel: 1, maxLevel: 3, questionCount: 15, secondsPerQuestion: 30,
                       capacity: 150, participantCount: 84, startsAt: hours(26),
                       durationMinutes: 15, status: .published, inviteCode: "BTLEARN"),
            Tournament(title: "A fairer starting line",
                       summary: "Explore what equal opportunity really takes.",
                       sdg: "SDG 10", topic: "Reduced inequalities", subject: "Tech",
                       minLevel: 2, maxLevel: 4, questionCount: 20, secondsPerQuestion: 30,
                       capacity: 100, participantCount: 56, startsAt: hours(72),
                       durationMinutes: 20, status: .published, inviteCode: "BTFAIR"),
            Tournament(title: "A future worth building",
                       summary: "Judge evidence behind solar microgrids and inclusive internet access.",
                       sdg: "SDG 9", topic: "Industry and innovation", subject: "Logic",
                       minLevel: 2, maxLevel: 4, questionCount: 20, secondsPerQuestion: 30,
                       capacity: 200, participantCount: 129, startsAt: hours(-48),
                       durationMinutes: 20, status: .completed, inviteCode: "BTFUTURE")
        ]
    }
}
