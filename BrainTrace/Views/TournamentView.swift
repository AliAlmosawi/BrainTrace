//
//  TournamentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//


import SwiftUI

// MARK: - Palette

private extension Color {
    static let btDeepGreen    = Color(red: 0.13, green: 0.27, blue: 0.25)
    static let btButtonGreen  = Color(red: 0.17, green: 0.39, blue: 0.35)
    static let btTealText     = Color(red: 0.12, green: 0.45, blue: 0.40)
    static let btMintFill     = Color(red: 0.84, green: 0.93, blue: 0.90)
    static let btLavenderFill = Color(red: 0.89, green: 0.88, blue: 0.96)
    static let btPurpleText   = Color(red: 0.36, green: 0.31, blue: 0.63)
    static let btInk          = Color(red: 0.08, green: 0.13, blue: 0.12)
}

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

struct TournamentView: View {
    @StateObject private var service = TournamentService()
    @State private var selectedFilter: TournamentFilter = .upcoming

    private var filtered: [Tournament] {
        switch selectedFilter {
        case .upcoming:
            service.tournaments.filter { $0.status == .published || $0.status == .live }
        case .myEvents:
            service.tournaments.filter { service.isJoined($0) && $0.status != .cancelled }
        case .completed:
            Array(service.tournaments.filter { $0.status == .completed }.reversed())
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
            background

            VStack(spacing: 0) {
                headerBar

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        titleBlock
                        filterChips

                        if let message = service.errorMessage {
                            Text(message)
                                .font(.footnote)
                                .foregroundColor(.red)
                        }

                        content
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
        }
        .onAppear { service.start() }
    }

    // MARK: Pieces

    @ViewBuilder
    private var content: some View {
        if service.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
        } else if filtered.isEmpty {
            emptyState
        } else {
            if let featured {
                FeaturedTournamentCard(tournament: featured) {
                    // TODO: open tournament detail
                }
            }
            ForEach(rows) { tournament in
                TournamentRow(tournament: tournament) {
                    // TODO: open tournament detail
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "trophy")
                .font(.system(size: 36))
                .foregroundColor(.btTealText)
            Text("No tournaments here yet")
                .font(.headline)
                .foregroundColor(.btInk)
            Text("Check back soon for new challenges.")
                .font(.subheadline)
                .foregroundColor(.gray)

            #if DEBUG
            Button("Add sample tournaments") { service.seedSampleTournaments() }
                .padding(.top, 8)
            #endif
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var background: some View {
        LinearGradient(
            colors: [
                Color(red: 0.89, green: 0.95, blue: 0.92),
                Color(red: 0.96, green: 0.95, blue: 0.91)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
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
                Text("View tournament")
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
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    BadgePill(text: tournament.badge, style: tournament.badgeStyle)
                    Spacer()
                    Text("Open ›")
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
}
