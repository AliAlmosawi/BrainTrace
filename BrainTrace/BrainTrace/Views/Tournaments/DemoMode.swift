//
//  DemoMode.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

// ============================================================
// DEMO MODE: delete this file when real roles are added.
// Then: remove the `DemoRoleSwitcher()` line in TestingDashboardView,
// and replace `DemoSession` with your real session object
// (it only needs an `isAdmin` property). The switch is shown on the
// Testing dashboard only, and AppState still requires a signed-in account.
// ============================================================

import SwiftUI
import Observation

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

/// Small card to switch between the Player and Admin views of Tournaments.
struct DemoRoleSwitcher: View {
    @Environment(DemoSession.self) private var session
    @Environment(TournamentStore.self) private var store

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

                Button {
                    store.reset(to: Tournament.demoSamples())
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .foregroundStyle(Color.btPrimary)
                }
                .accessibilityLabel("Reset demo data")
            }
        }
    }
}
