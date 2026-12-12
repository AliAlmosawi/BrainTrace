//
//  Tournament.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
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
        return calendar.isDateInToday(startsAt) || calendar.isDateInTomorrow(startsAt) ? .mint : .lavender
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
