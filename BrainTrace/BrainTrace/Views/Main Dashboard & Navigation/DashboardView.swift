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
    @State private var showInbox = false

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
            VStack(alignment: .leading, spacing: 20) {
                greetingSection
                profileRow
                QuickPlayCard { selectedTab = .play }
                circleSection
                upNextSection
                if isAdmin { adminSection }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(BrainTraceBackground())
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                // App logo (decoration only, it used to open an empty "Menu")
                Image(systemName: "brain.head.profile")
                    .foregroundStyle(Color.btPrimary)
                    .accessibilityHidden(true)
            }
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.subheadline.weight(.semibold))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Inbox") { showInbox = true }
                    .font(.subheadline)
                    .foregroundStyle(Color.btPrimary)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showInbox) { PlaceholderSheet(title: "Inbox") }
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
                             subtitle: "Approve AI-generated questions")
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Sections

    private var greetingSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(viewModel.greeting), \(player.firstName)")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Color.btTextDark)
            Text("A little curiosity goes a long way.")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
        }
        .padding(.top, 8)
    }

    private var profileRow: some View {
        HStack(spacing: 10) {
            Button { selectedTab = .profile } label: {
                HStack(spacing: 10) {
                    PlayerAvatar(size: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(player.handle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text("Level \(player.level) · \(player.levelTitle)")
                            .font(.caption)
                            .foregroundStyle(Color.btTextMuted)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open profile")

            Spacer()

            // Real streak: days in a row with at least one finished match
            Text(streakText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.btStreakText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.btStreakBG, in: Capsule())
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
                    // TODO: open Join Room screen (Feature 3) once it's built; Play has the code field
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

// MARK: - Placeholder for screens owned by other features
struct PlaceholderSheet: View {
    let title: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Text("\(title) – coming soon")
                .foregroundStyle(Color.btTextMuted)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    NavigationStack { DashboardView(selectedTab: .constant(.home)) }
        .previewEnvironment()
}
