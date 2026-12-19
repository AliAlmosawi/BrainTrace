//
//  TournamentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//


import SwiftUI
import Combine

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

    /// Admin view comes from the Firebase account (or the demo switch in Testing mode).
    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    private var filtered: [Tournament] {
        let all = store.tournaments.sorted { $0.startsAt < $1.startsAt }
        switch selectedFilter {
        case .upcoming:
            return all.filter { [.upcoming, .lobbyOpen, .live].contains($0.currentPhase) }
        case .myEvents:
            // Admins "host" everything for now; players see what they joined.
            return all.filter { isAdmin || store.isJoined($0) }
        case .completed:
            return Array(all.filter { $0.currentPhase == .ended }.reversed())
        }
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

            VStack(spacing: 0) {
                BrandHeader()    // no back arrow: this is a tab screen

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        titleBlock
                        if isAdmin {
                            Button("New tournament") { showNewTournament = true }
                                .buttonStyle(BTButtonStyle())
                        }
                        filterChips
                        content
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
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
                .font(.system(size: 36))
                .foregroundColor(.btTealText)
            Text("No tournaments here yet")
                .font(.headline)
                .foregroundColor(.btInk)
            Text(isAdmin ? "Tap New tournament to create the first one."
                         : "Check back soon for new challenges.")
                .font(.subheadline)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var headerBar: some View {
        HStack {
            Button {
                // TODO: back action
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.btTealText)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "brain.head.profile")
                    .foregroundColor(.btTealText)
                Text("Brain Trace")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btInk)
            }

            Spacer()

            Button("My events") {
                selectedFilter = .myEvents
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundColor(.btTealText)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ideas worth playing for")
                .font(.system(size: 30, weight: .semibold))
                .foregroundColor(.btInk)

            Text("Shared challenges. Real-world questions.")
                .font(.subheadline)
                .foregroundColor(.gray)
        }
        .padding(.top, 8)
    }

    private var filterChips: some View {
        HStack(spacing: 8) {
            ForEach(TournamentFilter.allCases) { filter in
                let isSelected = filter == selectedFilter
                Button {
                    selectedFilter = filter
                } label: {
                    Text(filter.rawValue)
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundColor(filter == .upcoming ? .btTealText : .btPurpleText)
                        .background(
                            Capsule().fill(filter == .upcoming ? Color.btMintFill : Color.btLavenderFill)
                        )
                        .overlay(
                            Capsule().stroke(
                                (filter == .upcoming ? Color.btTealText : Color.btPurpleText)
                                    .opacity(isSelected ? 0.6 : 0),
                                lineWidth: 1
                            )
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Components

struct BadgePill: View {
    let text: String
    let style: BadgeStyle

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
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
                    .font(.system(size: 20))
                    .foregroundColor(.btMintFill)
            }

            Text(tournament.title)
                .font(.system(size: 26, weight: .semibold))
                .foregroundColor(.white)

            Text(tournament.featuredSummary)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            Text(tournament.featuredDetails)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.7))

            Button(action: action) {
                Text(buttonTitle)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14).fill(Color.btButtonGreen)
                    )
            }
            .padding(.top, 4)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26).fill(Color.btDeepGreen)
        )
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
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.btTealText)
                }

                Text(tournament.title)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(.btInk)

                Text(tournament.details)
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    TournamentView()
        .previewEnvironment()
}
