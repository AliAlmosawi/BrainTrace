//
//  DemoMode.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

// ============================================================
// TESTING TOOLS ONLY (shown in Testing mode, never in Normal run):
//   - DemoRoleSwitcher:  view the app as Player or Admin
//   - DemoTimeControls:  move a tournament's start time so you don't wait hours
//
// Integration (Sprint 3): the sample tournaments, simulated learners and fake
// lobby names were removed. Tournaments are created by admins, and results
// come only from accounts that really played. In Normal run, admin rights come
// from the Firebase `admin` claim (see AppState.isAdmin).
// ============================================================

import SwiftUI
import Observation

// MARK: - Player / Admin switch

enum DemoRole: String, CaseIterable, Identifiable {
    case player = "Player"
    case admin = "Admin"

    var id: String { rawValue }
}

@Observable
final class DemoSession {
    var role: DemoRole {
        didSet { UserDefaults.standard.set(role.rawValue, forKey: "demo.role") }
    }

    var isAdmin: Bool { role == .admin }

    init() {
        let saved = UserDefaults.standard.string(forKey: "demo.role") ?? ""
        role = DemoRole(rawValue: saved) ?? .player
    }
}

/// Small card to switch between the Player and Admin views. Testing dashboard only.
struct DemoRoleSwitcher: View {
    @Environment(DemoSession.self) private var session

    var body: some View {
        @Bindable var session = session

        BTCard {
            HStack(spacing: 10) {
                Text("DEMO · VIEW AS")
                    .font(.caption2).bold()
                    .tracking(1.0)
                    .foregroundStyle(Color.btPrimary)

                Picker("View as", selection: $session.role) {
                    ForEach(DemoRole.allCases) { role in
                        Text(role.rawValue).tag(role)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }
}

// MARK: - Time controls (so you don't wait hours to test a tournament)

struct DemoTimeControls: View {
    let tournament: Tournament
    @Environment(TournamentStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DEMO · TIME CONTROLS")
                .btFont(size: 10, weight: .bold)
                .foregroundColor(.btPurpleText)

            HStack(spacing: 8) {
                control("Lobby in 20s") {
                    store.reschedule(tournament, to: Date().addingTimeInterval(20))
                }
                control("Start now") {
                    store.reschedule(tournament, to: Date().addingTimeInterval(-1))
                }
                control(tournament.hasStarted ? "Finish now" : "End now") {
                    if tournament.hasStarted {
                        store.finishNow(tournament)
                    } else {
                        store.reschedule(tournament, to: Date().addingTimeInterval(-Double(tournament.durationMinutes) * 60 - 60))
                    }
                }
            }
        }
        .btCard(fill: Color.btLavenderFill.opacity(0.6))
    }

    private func control(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .btFont(size: 12, weight: .semibold)
                .foregroundColor(.btPurpleText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.btSurface))
        }
        .buttonStyle(.plain)
    }
}
