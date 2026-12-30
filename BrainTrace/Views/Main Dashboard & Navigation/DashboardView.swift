//
//  DashboardView.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 05/12/2026.
//

import SwiftUI

// Integration: no NavigationStack here — the Home tab (MainTabView) owns it.
struct DashboardView: View {
    @Binding var selectedTab: AppTab
    @State private var viewModel = DashboardViewModel()

    // Integration: real account, tournaments and admin role
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo
    @Environment(TournamentStore.self) private var store
    @Environment(PlayerStore.self) private var player
    @State private var showCreateRoom = false
    @State private var showAdminQueue = false
    @State private var selectedTournament: UUID?

    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Sea header with the greeting, profile and streak.
                BTHeroHeader {
                    VStack(alignment: .leading, spacing: 16) {
                        brandRow
                        profileRow
                        greetingSection
                    }
                }
                VStack(alignment: .leading, spacing: 20) {
                    QuickPlayCard {
                        appState.startQuickPlay = true      // Play starts matching right away
                        selectedTab = .play
                    }
                    .padding(.top, -44)                     // overlaps the header
                    circleSection
                    upNextSection
                    if isAdmin { adminSection }
                }
                .btReadableWidth()
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(BrainTraceBackground())
        .toolbar(.hidden, for: .navigationBar)              // the header shows the app name
        .navigationDestination(isPresented: $showCreateRoom) { CreateRoomView(showsCancel: false) }
        .navigationDestination(isPresented: $showAdminQueue) { AdminQueueView() }
        .navigationDestination(item: $selectedTournament) { id in TournamentDetailView(id: id) }
        .task(id: refreshKey) {
            viewModel.refresh(tournaments: store.tournaments, isJoined: store.isJoined)
        }
    }

    /// Changes whenever the account, the tournaments or what you joined change.
    private var refreshKey: String {
        "\(auth.user?.uid ?? "")|\(store.tournaments.map { "\($0.id)\($0.startsAt)\($0.isCancelled)" })|\(store.joinedIDs.count)"
    }

    private var streakText: String {
        switch player.streak {
        case 0:  "No streak yet"
        case 1:  "1-day streak"
        default: "\(player.streak)-day streak"
        }
    }

    // Integration: admin entry to the question review queue (Feature 14)
    private var adminSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Admin", trailing: "")
            Button { showAdminQueue = true } label: {
                BTActionTile(icon: "checklist", title: "Review queue",
                             subtitle: "Reports, quizzes and AI questions")
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Sections

    /// App name at the top of the header (it used to be in the navigation bar).
    private var brandRow: some View {
        Label("Brain Trace", systemImage: "brain.head.profile")
            .font(.caption.weight(.heavy))
            .textCase(.uppercase)
            .tracking(1.2)
            .opacity(0.85)
            .accessibilityAddTraits(.isHeader)
    }

    private var greetingSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(viewModel.greeting), \(player.firstName)")
                .font(.largeTitle.weight(.bold))
                .minimumScaleFactor(0.7)
            Text("A little curiosity goes a long way.")
                .font(.subheadline)
                .opacity(0.85)
        }
    }

    private var profileRow: some View {
        HStack(spacing: 10) {
            Button { selectedTab = .profile } label: {
                HStack(spacing: 10) {
                    PlayerAvatar(size: 44)
                        .background(Circle().fill(.white))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(player.handle)
                            .font(.subheadline.weight(.semibold))
                        Text("Level \(player.level) · \(player.levelTitle)")
                            .font(.caption)
                            .opacity(0.8)
                    }
                }
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open profile")

            Spacer()

            // Real streak: days in a row with at least one finished match
            Label(streakText, systemImage: "flame.fill")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.white.opacity(0.18), in: Capsule())
        }
    }

    private var circleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Or bring your own circle")
                .font(.headline)
                .foregroundStyle(Color.btTextDark)
            HStack(spacing: 10) {
                CircleActionButton(title: "Create room") {
                    showCreateRoom = true          // Feature 3 (Sayed Ali)
                }
                CircleActionButton(title: "Join room") {
                    // Opens Play with the cursor in the room-code box (Feature 3 · Sayed Ali)
                    appState.focusRoomCode = true
                    selectedTab = .play
                }
            }
        }
    }

    private var upNextSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Up next", trailing: "Tournaments →") {
                selectedTab = .tournaments
            }
            if let next = viewModel.nextTournament {
                DashboardTournamentRow(tournament: next) {
                    selectedTournament = viewModel.nextTournamentID   // Feature 4 (Ali AlMawlani)
                }
            } else {
                Text("No tournaments scheduled yet.")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .btCard()
            }
        }
    }
}

#Preview {
    NavigationStack { DashboardView(selectedTab: .constant(.home)) }
        .previewEnvironment()
}
