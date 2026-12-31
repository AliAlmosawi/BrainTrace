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
//  Admins get their own tabs instead (AdminTabView below): Review, Tournaments,
//  Manage and Settings. They don't see the player screens.
//

import SwiftUI

struct MainTabView: View {
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo

    var body: some View {
        if appState.isAdmin(auth: auth, demo: demo) {
            AdminTabView()
        } else if appState.mode == .normal && auth.isSignedIn && !auth.isRoleKnown {
            // Still checking whether this account is an admin (a moment after logging in).
            ZStack {
                BrainTraceBackground()
                ProgressView()
            }
        } else {
            PlayerTabView()
        }
    }
}

/// The four player tabs from the Figma prototype.
private struct PlayerTabView: View {
    @State private var selection: AppTab = .home

    @Environment(TournamentStore.self) private var store
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo
    @State private var shownNotice: TournamentNotice?

    /// Tournament notices (cancelled, started, schedule changed) are for players. Admins don't see them.
    private var pendingNotice: TournamentNotice? {
        appState.isAdmin(auth: auth, demo: demo) ? nil : store.notices.first { !$0.seen }
    }

    /// Changes when a round closes or a tournament you joined ends (and once your answers have loaded).
    private var tournamentRunKey: String {
        store.tournaments.filter { store.isJoined($0) && $0.hasStarted }.map { t in
            let answered = t.rounds.map { store.roundPlay(in: t.id, round: $0.number).responses.count }.reduce(0, +)
            return "\(t.id)|\(t.rounds.filter(\.isClosed).count)|\(t.isComplete)|\(answered > 0)"
        }.joined(separator: ",")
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
        // Badges earned while no match screen is open, e.g. when a tournament ends (Feature 10).
        .announcesNewBadges(isFallback: true)
        // Pop-up when a tournament you joined is cancelled, starts, or changes schedule (Ali AlMawlani).
        .onChange(of: pendingNotice?.id, initial: true) {
            if shownNotice == nil { shownNotice = pendingNotice }
        }
        // Keeps tournaments you joined going when no admin has the app open.
        .hostsTournaments()
        // Saves a tournament result as soon as your run is over, whichever screen you're on.
        .task(id: tournamentRunKey) {
            await PlayerStore.shared.waitForCloud()      // so a new phone doesn't save it twice
            guard !Task.isCancelled else { return }
            for tournament in store.tournaments where store.isJoined(tournament) {
                TournamentHistory.recordIfFinished(tournament, store: store, player: PlayerStore.shared)
            }
        }
        // Rooms you left before everyone finished: save their final result (Feature 5).
        .task(id: auth.user?.uid) {
            await PlayerStore.shared.waitForCloud()
            guard !Task.isCancelled, let uid = auth.user?.uid else { return }
            RoomSettler.settle(userID: uid)
        }
        .sheet(item: $shownNotice) { notice in
            NoticeSheet(notice: notice) { selection = .tournaments }
                .presentationDetents([.medium])
        }
    }
}

/// What an admin sees after logging in: only the admin tools.
private struct AdminTabView: View {
    private enum AdminTab: Hashable { case review, tournaments, manage, settings }

    @State private var selection: AdminTab = .review
    @State private var profile = ProfileViewModel()   // Settings needs it (Edit profile is hidden for admins)

    var body: some View {
        TabView(selection: $selection) {
            // Feature 14 · Sayed Ali
            Tab("Review", systemImage: "checklist", value: AdminTab.review) {
                NavigationStack { AdminQueueView() }
            }
            // Feature 13 · Ali AlMawlani (shows New tournament and Manage for admins)
            Tab("Tournaments", systemImage: "trophy", value: AdminTab.tournaments) {
                NavigationStack { TournamentView() }
            }
            // Feature 15 · Mujtaba
            Tab("Manage", systemImage: "person.2.badge.gearshape", value: AdminTab.manage) {
                NavigationStack { AdminManagementView() }
            }
            Tab("Settings", systemImage: "gearshape", value: AdminTab.settings) {
                NavigationStack { AccountSettingsView(profile: profile) }
            }
        }
        .tint(Color.btPrimary)
        // Whichever tab is open: starts tournaments on time and moves their rounds on.
        .hostsTournaments()
    }
}

/// Tournament pop-up: cancelled, started or schedule changed.
struct NoticeSheet: View {
    let notice: TournamentNotice
    /// Opens the Tournaments tab (offered when the tournament has started).
    var onOpenTournaments: () -> Void = {}

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: notice.icon)
                .btFont(size: 34)
                .foregroundStyle(notice.kind == .cancelled ? Color.btDanger : Color.btPrimary)

            Text(notice.heading)
                .btFont(size: 22, weight: .semibold)
                .foregroundStyle(Color.btInk)

            Text(notice.tournamentTitle)
                .btFont(size: 16, weight: .medium)
                .foregroundStyle(Color.btPrimary)

            Text(notice.message)
                .btFont(size: 14)
                .foregroundStyle(Color.btMuted)
                .multilineTextAlignment(.center)

            Spacer(minLength: 8)

            if notice.kind == .started {
                Button("Go to tournament") {
                    onOpenTournaments()
                    dismiss()
                }
                .buttonStyle(BTPrimaryButtonStyle())
                Button("Later") { dismiss() }
                    .buttonStyle(BTSecondaryButtonStyle())
            } else {
                Button("OK") { dismiss() }
                    .buttonStyle(BTPrimaryButtonStyle())
            }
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
