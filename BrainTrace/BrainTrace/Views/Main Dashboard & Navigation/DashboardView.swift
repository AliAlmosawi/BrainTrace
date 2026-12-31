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

    // Integration: real account and tournaments
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(TournamentStore.self) private var store
    @Environment(PlayerStore.self) private var player
    @State private var showCreateRoom = false
    @State private var selectedTournament: UUID?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Greeting tile with the mascot.
                BTHeroHeader(mascotWidth: 170) {
                    VStack(alignment: .leading, spacing: 14) {
                        profileButton
                        greetingSection
                    }
                    .padding(.trailing, 140)      // the mascot's place
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        // Real streak: days in a row with at least one finished match
                        StatTile(icon: "flame.fill", value: streakText, caption: "Your streak")
                            .accessibilityElement(children: .combine)
                        Button { selectedTab = .profile } label: {
                            StatTile(icon: "star.fill", value: "Level \(player.level)", caption: player.levelTitle)
                        }
                        .buttonStyle(BTTileButtonStyle())
                    }
                    .fixedSize(horizontal: false, vertical: true)      // both as tall as the taller one
                    HStack(spacing: 12) {
                        QuickPlayTile {
                            appState.startQuickPlay = true      // Play starts matching right away
                            selectedTab = .play
                        }
                        VStack(spacing: 12) {
                            ActionTile(title: "Create room", icon: "plus", color: .btCreate, ink: .btCreateInk) {
                                showCreateRoom = true          // Feature 3 (Sayed Ali)
                            }
                            ActionTile(title: "Join room", icon: "number", color: .btJoin, ink: .btJoinInk) {
                                // Opens Play with the cursor in the room-code box (Feature 3 · Sayed Ali)
                                appState.focusRoomCode = true
                                selectedTab = .play
                            }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    upNextSection
                        .padding(.top, 10)
                }
                .padding(.horizontal, 16)
                .btReadableWidth()
                .padding(.bottom, 24)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(BrainTraceBackground())
        .toolbar(.hidden, for: .navigationBar)              // the header shows the app name
        .navigationDestination(isPresented: $showCreateRoom) { CreateRoomView(showsCancel: false) }
        .navigationDestination(item: $selectedTournament) { id in TournamentDetailView(id: id) }
        .task(id: refreshKey) {
            viewModel.refresh(tournaments: store.tournaments, isJoined: store.isJoined)
        }
    }

    /// Changes whenever the account, the tournaments or what you joined change.
    private var refreshKey: String {
        "\(auth.user?.uid ?? "")|\(store.tournaments.map { "\($0.id)\($0.startsAt)\($0.isCancelled)\($0.hasStarted)\($0.isComplete)\($0.isFull)" })|\(store.joinedIDs.count)"
    }

    private var streakText: String {
        switch player.streak {
        case 0:  "Start today"
        case 1:  "1 day"
        default: "\(player.streak) days"
        }
    }

    // MARK: Sections

    private var greetingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(viewModel.greeting), \(player.firstName)")
                .font(.title.weight(.heavy))
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("A little curiosity goes a long way.")
                .font(.subheadline)
                .opacity(0.8)
        }
    }

    private var profileButton: some View {
        Button { selectedTab = .profile } label: {
            HStack(spacing: 8) {
                PlayerAvatar(size: 36)
                    .background(Circle().fill(Color.btSurface))
                // The display name stands in until the handle is ready.
                Text(player.handle.isEmpty ? player.displayName : player.handle)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open profile")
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
