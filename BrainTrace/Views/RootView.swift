//
//  RootView.swift
//  BrainTrace
//
//  Top-level router. The startup screen picks the mode; after that:
//  - Normal run: Welcome / sign-in flow when signed out, the tabbed app when signed in.
//  - Testing mode: the Testing dashboard.
//  The two experiences never share screens or state beyond the Firebase session.
//

import SwiftUI

struct RootView: View {
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(PlayerStore.self) private var player
    @Environment(TournamentStore.self) private var tournaments

    var body: some View {
        Group {
            switch appState.mode {
            case nil:
                StartupView()
            case .normal:
                NormalRunView()
            case .testing:
                TestingDashboardView()
            }
        }
        .task { auth.start() }
        // Integration: load the signed-in account's own data (and nobody else's).
        .onChange(of: auth.user, initial: true) {
            player.switchUser(id: auth.user?.uid, email: auth.user?.email)
            FriendStore.shared.switchUser(id: auth.user?.uid) // Feature 11: this account's friends
            tournaments.setCurrentUser(id: auth.user?.uid, name: player.displayName)
        }
        .onChange(of: player.displayName) {
            tournaments.setCurrentUser(id: auth.user?.uid, name: player.displayName)
        }
        .animation(.easeInOut(duration: 0.25), value: appState.mode)
    }
}

/// The real user experience.
private struct NormalRunView: View {
    @Environment(AuthService.self) private var auth
    @Environment(PlayerStore.self) private var player

    var body: some View {
        if auth.isCheckingSession {
            BrainTraceBackground()
        } else if auth.isSignedIn && !auth.needsOnboarding {
            MainTabView()
                // Feature 1: players who skipped the handle get a unique one reserved.
                .task(id: auth.user?.uid) {
                    QuestionPool.shared.startListening()   // Feature 14: approved questions for rooms
                    await HandleService.ensureHandle(for: player)
                }
        } else {
            // Welcome → Sign up / Log in (→ profile setup after sign-up).
            NavigationStack { WelcomeView() }
        }
    }
}

#Preview {
    RootView()
        .environment(AuthService())
        .environment(AppState())
        .environment(TournamentStore())
        .environment(PlayerStore.shared)
        .environment(DemoSession())
}
