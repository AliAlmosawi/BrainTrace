//
//  DemoMode.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

// ============================================================
// DEMO MODE: delete this file when real accounts are added.
// Then: remove the `DemoRoleSwitcher()` line in TournamentView,
// and replace `DemoSession` with your real session object
// (it only needs an `isAdmin` property).
// ============================================================

import SwiftUI
import Combine

enum DemoRole: String, CaseIterable, Identifiable {
    case player = "Player"
    case admin = "Admin"

    var id: String { rawValue }
}

@MainActor
final class DemoSession: ObservableObject {
    @Published var role: DemoRole {
        didSet { UserDefaults.standard.set(role.rawValue, forKey: "demo.role") }
    }

    var isAdmin: Bool { role == .admin }

    init() {
        let saved = UserDefaults.standard.string(forKey: "demo.role") ?? ""
        role = DemoRole(rawValue: saved) ?? .player
    }
}

struct DemoRoleSwitcher: View {
    @EnvironmentObject private var session: DemoSession
    @EnvironmentObject private var store: TournamentStore

    var body: some View {
        HStack(spacing: 10) {
            Text("DEMO · View as")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.btPurpleText)

            Picker("View as", selection: $session.role) {
                ForEach(DemoRole.allCases) { role in
                    Text(role.rawValue).tag(role)
                }
            }
            .pickerStyle(.segmented)

            Button {
                store.reset(to: Tournament.demoSamples())
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .foregroundColor(.btPurpleText)
            }
            .accessibilityLabel("Reset demo data")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14).fill(Color.btLavenderFill.opacity(0.6))
        )
    }
}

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
