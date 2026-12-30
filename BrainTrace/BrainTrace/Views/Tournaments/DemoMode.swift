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

// MARK: - Simulated players (try a tournament on your own)

struct DemoSimulatedPlayers: View {
    let tournament: Tournament
    @Environment(TournamentStore.self) private var store
    @State private var countText = "7"
    @FocusState private var isTyping: Bool
    @State private var message: String?

    private var count: Int { Int(countText) ?? 0 }

    private var simulated: Int { store.simulatedPlayerCount(in: tournament) }
    private var canChange: Bool {
        !tournament.hasStarted && (tournament.currentPhase == .upcoming || tournament.currentPhase == .lobbyOpen)
    }
    private var placesLeft: Int { max(0, tournament.capacity - tournament.participantCount) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DEMO · SIMULATED PLAYERS")
                .btFont(size: 10, weight: .bold)
                .foregroundColor(.btPurpleText)

            Text(simulated == 0
                 ? "Fill the tournament with pretend players. They answer every round on their own (about 2–6 s a question, 40–90% right)."
                 : "\(simulated) simulated \(simulated == 1 ? "player has" : "players have") joined. Switch the demo view to Player to join and play against them.")
                .btFont(size: 12)
                .foregroundColor(.btInk)
                .fixedSize(horizontal: false, vertical: true)

            if canChange {
                HStack(spacing: 8) {
                    Text("How many?")
                        .btFont(size: 13, weight: .semibold)
                        .foregroundColor(.btPurpleText)
                    TextField("7", text: $countText)
                        .keyboardType(.numberPad)
                        .focused($isTyping)
                        .multilineTextAlignment(.center)
                        .btFont(size: 15, weight: .semibold)
                        .foregroundColor(.btInk)
                        .frame(width: 70)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.btSurface))
                        .onChange(of: countText) { _, new in
                            let digits = String(new.filter(\.isNumber).prefix(3))
                            if digits != new { countText = digits }
                        }
                    Text("\(placesLeft) \(placesLeft == 1 ? "place" : "places") left")
                        .btFont(size: 11)
                        .foregroundColor(.btMuted)
                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    control(count > 0 ? "Add \(min(count, placesLeft))" : "Add", enabled: placesLeft > 0 && count > 0) {
                        isTyping = false
                        do {
                            try store.addSimulatedPlayers(count, to: tournament)
                            message = count > placesLeft ? "Only \(placesLeft) places were left, so \(placesLeft) were added." : nil
                        } catch {
                            message = (error as? LocalizedError)?.errorDescription ?? "Couldn't add players."
                        }
                    }
                    control("Remove all", enabled: simulated > 0) {
                        store.removeSimulatedPlayers(from: tournament)
                    }
                }
            } else if simulated > 0 || tournament.hasStarted {
                Text("Players can only be added before the tournament starts.")
                    .btFont(size: 11)
                    .foregroundColor(.btMuted)
            }

            if let message {
                Text(message)
                    .btFont(size: 11)
                    .foregroundColor(.btDanger)
            }
        }
        .btCard(fill: Color.btLavenderFill.opacity(0.6))
    }

    private func control(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .btFont(size: 12, weight: .semibold)
                .foregroundColor(.btPurpleText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.btSurface))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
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
