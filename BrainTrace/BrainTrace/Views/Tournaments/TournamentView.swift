//
//  TournamentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//


import SwiftUI

// MARK: - Small types

enum TournamentFilter: String, CaseIterable, Identifiable {
    case upcoming = "Upcoming"
    case myEvents = "My events"
    case completed = "Completed"

    var id: String { rawValue }
}

enum BadgeStyle {
    case mint, lavender
}

// MARK: - Screen

// Integration: no NavigationStack here — the Tournaments tab (MainTabView) owns it.
struct TournamentView: View {
    @Environment(TournamentStore.self) private var store
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo

    @State private var selectedFilter: TournamentFilter = .upcoming
    @State private var selectedID: UUID?
    @State private var showNewTournament = false
    @State private var completedFilters = CompletedFilters()
    @Environment(\.dismiss) private var dismiss
    /// true when pushed from another screen (Testing dashboard); the tab version has no back arrow.
    var showsBack = false

    /// Admin view comes from the Firebase account (or the demo switch in Testing mode).
    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    private var filtered: [Tournament] {
        let all = store.tournaments.sorted { $0.startsAt < $1.startsAt }
        switch selectedFilter {
        case .upcoming:
            return all.filter { [.upcoming, .lobbyOpen, .live].contains($0.currentPhase) }
        case .myEvents:
            // Admins see the tournaments they created; players see what they joined.
            if isAdmin {
                guard let me = store.currentUserID else { return [] }
                return all.filter { $0.createdByID == me }
            }
            return all.filter { store.isJoined($0) }
        case .completed:
            return completedFilters.apply(to: all) { isMine($0) }
        }
    }

    /// "Made by me" for admins, "Joined" for players.
    private func isMine(_ tournament: Tournament) -> Bool {
        if isAdmin { return store.currentUserID.map { tournament.createdByID == $0 } ?? false }
        return store.isJoined(tournament)
    }

    // The soonest upcoming tournament becomes the big dark card.
    private var featured: Tournament? {
        selectedFilter == .upcoming ? filtered.first : nil
    }

    private var rows: [Tournament] {
        selectedFilter == .upcoming ? Array(filtered.dropFirst()) : filtered
    }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    // Tab screen: no back arrow.
                    BTPageHeader(title: "Ideas worth playing for",
                                 subtitle: "Shared challenges. Real-world questions.",
                                 onBack: showsBack ? { dismiss() } : nil)
                    VStack(alignment: .leading, spacing: 16) {
                        if let error = store.syncError {
                            BTErrorText(message: error)
                        }
                        if isAdmin {
                            Button("New tournament") { showNewTournament = true }
                                .buttonStyle(BTButtonStyle())
                        }
                        filterChips
                        if selectedFilter == .completed {
                            CompletedFilterBar(filters: $completedFilters,
                                               resultCount: filtered.count,
                                               mineTitle: isAdmin ? "Made by me" : "Joined")
                        }
                        content
                    }
                    .btReadableWidth()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { store.retrySync() }
        .navigationDestination(item: $selectedID) { id in
            TournamentDetailView(id: id)
        }
        // Integration: admins create tournaments here (there is no sample data)
        .sheet(isPresented: $showNewTournament) {
            NewTournamentView { id in selectedID = id }
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private var content: some View {
        if filtered.isEmpty {
            emptyState
        } else {
            if let featured {
                FeaturedTournamentCard(
                    tournament: featured,
                    buttonTitle: isAdmin ? "Manage tournament" : "View tournament"
                ) {
                    selectedID = featured.id
                }
            }
            ForEach(rows) { tournament in
                TournamentRow(tournament: tournament, trailingLabel: trailingLabel(for: tournament)) {
                    selectedID = tournament.id
                }
            }
        }
    }

    private func trailingLabel(for tournament: Tournament) -> String {
        if tournament.isCancelled { return "Cancelled" }
        if isAdmin { return "Manage ›" }
        if store.isJoined(tournament) { return "Joined ›" }
        return "Open ›"
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "trophy")
                .btFont(size: 36)
                .foregroundColor(.btTealText)
            let searching = selectedFilter == .completed && completedFilters.isActive
            Text(searching ? "No matches" : "No tournaments here yet")
                .font(.headline)
                .foregroundColor(.btInk)
            Text(searching ? "Try another search or tap Reset."
                 : isAdmin ? "Tap New tournament to create the first one."
                           : "Check back soon for new challenges.")
                .font(.subheadline)
                .foregroundColor(.btMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var filterChips: some View {
        // Scrolls sideways when large text sizes make the chips wider than the screen.
        ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
            ForEach(TournamentFilter.allCases) { filter in
                let isSelected = filter == selectedFilter
                Button {
                    selectedFilter = filter
                } label: {
                    Text(filter.rawValue)
                        .btFont(size: 13, weight: .semibold)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundColor(isSelected ? .white : .btInk)
                        .background(
                            Capsule().fill(isSelected ? Color.btPrimary : Color.btSurface)
                                .btSoftShadow(radius: 4, y: 2)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6) // room for the chip shadows
        }
        .scrollClipDisabled()
    }
}

// MARK: - Components

struct BadgePill: View {
    let text: String
    let style: BadgeStyle

    var body: some View {
        Text(text)
            .btFont(size: 11, weight: .semibold)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundColor(style == .mint ? .btTealText : .btPurpleText)
            .background(
                Capsule().fill(style == .mint ? Color.btMintFill : Color.btLavenderFill)
            )
    }
}

struct FeaturedTournamentCard: View {
    let tournament: Tournament
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                BadgePill(text: tournament.badge, style: tournament.badgeStyle)
                Spacer()
                Image(systemName: "trophy")
                    .btFont(size: 20)
                    .foregroundColor(.btMintFill)
            }

            Text(tournament.title)
                .btFont(size: 26, weight: .semibold)
                .foregroundColor(.white)

            Text(tournament.featuredSummary)
                .btFont(size: 14)
                .foregroundColor(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            Text(tournament.featuredDetails)
                .btFont(size: 12)
                .foregroundColor(.white.opacity(0.7))

            Button(action: action) {
                Text(buttonTitle)
                    .btFont(size: 16, weight: .semibold)
                    .foregroundColor(Color.btHeroEnd)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(.white))
            }
            .padding(.top, 4)
        }
        .btHeroCard(radius: 26, padding: 20)
    }
}

struct TournamentRow: View {
    let tournament: Tournament
    let trailingLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    BadgePill(text: tournament.badge, style: tournament.badgeStyle)
                    Spacer()
                    Text(trailingLabel)
                        .btFont(size: 12, weight: .medium)
                        .foregroundColor(.btTealText)
                }

                Text(tournament.title)
                    .btFont(size: 19, weight: .semibold)
                    .foregroundColor(.btInk)

                Text(tournament.details)
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.btSurface)
                    .shadow(color: .btShadow, radius: 8, y: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    TournamentView()
        .previewEnvironment()
}
