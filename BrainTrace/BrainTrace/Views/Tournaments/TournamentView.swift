//
//  TournamentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//  Restyled to the Brain Trace theme (Theme.swift).
//

import SwiftUI

enum TournamentFilter: String, CaseIterable, Identifiable {
    case upcoming = "Upcoming"
    case myEvents = "My events"
    case completed = "Completed"

    var id: String { rawValue }
}

// Tournaments list. No NavigationStack here: it's pushed from HomeView.
struct TournamentView: View {
    @Environment(TournamentStore.self) private var store
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo

    @State private var selectedFilter: TournamentFilter = .upcoming
    @State private var selectedID: UUID?

    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    private var filtered: [Tournament] {
        let all = store.tournaments.sorted { $0.startsAt < $1.startsAt }
        switch selectedFilter {
        case .upcoming:
            return all.filter { $0.status == .published || $0.status == .live }
        case .myEvents:
            // Admins "host" everything for now; players see what they joined.
            return all.filter { isAdmin || store.isJoined($0) }
        case .completed:
            return Array(all.filter { $0.status == .completed }.reversed())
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
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {

                    BTEyebrow(text: "TOURNAMENTS")

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Ideas worth playing for")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text("Shared challenges. Real-world questions.")
                            .foregroundStyle(Color.btMuted)
                    }

                    filterChips
                    content
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .navigationDestination(item: $selectedID) { id in
            TournamentDetailView(id: id)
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
        if tournament.status == .cancelled { return "Cancelled" }
        if isAdmin { return "Manage ›" }
        if store.isJoined(tournament) { return "Joined ›" }
        return "Open ›"
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "trophy")
                .font(.largeTitle)
                .foregroundStyle(Color.btPrimary)
            Text("No tournaments here yet")
                .font(.headline)
                .foregroundStyle(Color.btInk)
            Text("Check back soon for new challenges.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    // Selected chip is filled green, like the room-size tiles in CreateRoomView.
    private var filterChips: some View {
        HStack(spacing: 8) {
            ForEach(TournamentFilter.allCases) { filter in
                let isOn = filter == selectedFilter
                Button {
                    selectedFilter = filter
                } label: {
                    Text(filter.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isOn ? .white : Color.btPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(isOn ? Color.btPrimary : Color.white))
                        .overlay(
                            Capsule().stroke(isOn ? Color.clear : Color.btPrimary.opacity(0.15),
                                             lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Components

/// Date pill: mint for today/tomorrow, white outline for later dates.
struct BadgePill: View {
    let text: String
    let style: BadgeStyle

    var body: some View {
        Text(text)
            .font(.caption).bold()
            .tracking(0.8)
            .foregroundStyle(style == .soon ? Color.btPrimary : Color.btMuted)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(style == .soon ? Color.btCardTint : Color.white))
            .overlay(
                Capsule().stroke(style == .soon ? Color.clear : Color.btPrimary.opacity(0.15),
                                 lineWidth: 1)
            )
    }
}

/// Dark hero card, same look as the info card on LoginView.
struct FeaturedTournamentCard: View {
    let tournament: Tournament
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                BadgePill(text: tournament.badge, style: tournament.badgeStyle)
                Spacer()
                Image(systemName: "trophy")
                    .font(.title3)
                    .foregroundStyle(Color.btCardTint)
            }

            Text(tournament.title)
                .font(.title2).bold()
                .foregroundStyle(.white)

            Text(tournament.featuredSummary)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            Text(tournament.featuredDetails)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))

            Button(action: action) {
                Text(buttonTitle)
            }
            .buttonStyle(BTSecondaryButtonStyle())
            .padding(.top, 4)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.btPrimaryDark)
        )
    }
}

struct TournamentRow: View {
    let tournament: Tournament
    let trailingLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            BTCard(tint: .white) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        BadgePill(text: tournament.badge, style: tournament.badgeStyle)
                        Spacer()
                        Text(trailingLabel)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.btPrimary)
                    }

                    Text(tournament.title)
                        .font(.headline)
                        .foregroundStyle(Color.btInk)

                    Text(tournament.details)
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.btPrimary.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { TournamentView() }
        .environment(TournamentStore(seed: Tournament.demoSamples()))
        .environment(DemoSession())
        .environment(AppState())
        .environment(AuthService())
}
