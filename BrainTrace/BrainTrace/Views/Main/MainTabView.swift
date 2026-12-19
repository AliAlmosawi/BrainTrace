//
//  MainTabView.swift
//  BrainTrace
//
//  The signed-in app: the four tabs from the Figma prototype
//  (Home | Play | Tournaments | Profile).
//  Each tab owns its own NavigationStack, so screens pushed inside a tab keep
//  the tab bar and the selected tab is always highlighted.
//
//  Home        → DashboardView      (Feature 2 · Huzaifa)
//  Play        → PlayView           (hub: Feature 3 · Sayed Ali, Feature 8 · Ali Hubail)
//  Tournaments → TournamentView     (Features 4, 13 · Ali AlMawlani)
//  Profile     → ProfileView        (Feature 11 · Huzaifa) → Settings → Achievements (Feature 10 · Mujtaba)
//

import SwiftUI

struct MainTabView: View {
    @State private var selection: AppTab = .home

    @Environment(TournamentStore.self) private var store
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo
    @State private var shownNotice: TournamentNotice?

    /// Cancellation notices are for players. Admins don't see them.
    private var pendingNotice: TournamentNotice? {
        appState.isAdmin(auth: auth, demo: demo) ? nil : store.notices.first { !$0.seen }
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                NavigationStack { DashboardView(selectedTab: $selection) }
            }
            Tab("Play", systemImage: "play.circle", value: AppTab.play) {
                NavigationStack { PlayView() }
            }
            Tab("Tournaments", systemImage: "trophy", value: AppTab.tournaments) {
                NavigationStack { TournamentView() }
            }
            Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) {
                NavigationStack { ProfileView() }
            }
        }
        .tint(Color.btPrimary)
        // Shows a notice when an organizer cancels a tournament you joined (Ali AlMawlani).
        .onChange(of: pendingNotice?.id, initial: true) {
            if shownNotice == nil { shownNotice = pendingNotice }
        }
        .sheet(item: $shownNotice) { notice in
            NoticeSheet(notice: notice)
                .presentationDetents([.medium])
        }
    }
}

/// "Tournament cancelled" notice (from the Tournaments feature).
struct NoticeSheet: View {
    let notice: TournamentNotice

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "bell.badge")
                .font(.system(size: 34))
                .foregroundStyle(Color.btPrimary)

            Text("Tournament cancelled")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.btInk)

            Text(notice.tournamentTitle)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.btPrimary)

            Text(notice.message)
                .font(.system(size: 14))
                .foregroundStyle(Color.btMuted)
                .multilineTextAlignment(.center)

            Spacer(minLength: 8)

            Button("OK") { dismiss() }
                .buttonStyle(BTPrimaryButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrainTraceBackground())
        .onDisappear { store.markSeen(notice) }   // also covers swiping the sheet away
    }
}

#Preview {
    MainTabView()
        .previewEnvironment()
}
