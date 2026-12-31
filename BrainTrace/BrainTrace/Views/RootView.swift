//
//  RootView.swift
//  BrainTrace
//
//  Top-level router: Welcome / sign-in when signed out, the tabbed app when signed in.
//

import SwiftUI

struct RootView: View {
    @Environment(AuthService.self) private var auth
    @Environment(PlayerStore.self) private var player
    @Environment(TournamentStore.self) private var tournaments
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        SignedInOrWelcomeView()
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
    }
}

private struct SignedInOrWelcomeView: View {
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
                    // No answer (offline or very slow): leave it for the next launch.
                    guard await player.waitForCloud(timeout: .seconds(60)), !Task.isCancelled else { return }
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
}
