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
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch appState.mode {
            case nil:
                StartupView()
            case .normal:
                NormalRunView()
            case .testing:
                TestingDashboardView()
                    .suspensionGate()   // Feature 15: suspended players are locked out here too
            }
        }
        .task { auth.start() }
        // Integration: load the signed-in account's own data (and nobody else's).
        .onChange(of: auth.user, initial: true) {
            player.switchUser(id: auth.user?.uid, email: auth.user?.email)
            QuizStore.shared.switchUser(id: auth.user?.uid)   // Feature 12: this account's quizzes
            FriendStore.shared.switchUser(id: auth.user?.uid) // Feature 11: this account's friends
            LearningStore.shared.switchUser(id: auth.user?.uid) // Feature 7: this account's skill scores
            StudyReminders.shared.switchUser(id: auth.user?.uid) // A5: this account's reminders
            tournaments.setCurrentUser(id: auth.user?.uid, name: player.displayName)
        }
        // A5: plan the reminders again after every match (and synced matches) and on opening the app.
        .onChange(of: player.matches.count) {
            Task { await StudyReminders.shared.reschedule() }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active { Task { await StudyReminders.shared.reschedule() } }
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
                .suspensionGate()   // Feature 15 · Mujtaba: suspended players are locked out
                // Feature 1: players who skipped the handle get a unique one reserved.
                .task(id: auth.user?.uid) {
                    QuestionPool.shared.startListening()   // Feature 14: approved questions for rooms
                    // A4: on a new phone, get the account's real settings from the cloud first,
                    // so an automatic handle is never saved over the one the player chose.
                    await player.waitForCloud()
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
