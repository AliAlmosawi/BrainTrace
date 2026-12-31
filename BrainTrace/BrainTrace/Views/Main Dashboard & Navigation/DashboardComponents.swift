//
//  DashboardComponents.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 05/12/2026.
//

import SwiftUI

struct SectionHeader: View {
    let title: String
    let trailing: String
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.btTextDark)
            Spacer()
            if let action {
                Button(trailing, action: action)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            } else {
                Text(trailing)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
        }
    }
}

/// Home's biggest tile: starts a quick match.
struct QuickPlayTile: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: "play.fill").font(.title)
                Spacer(minLength: 24)
                Text("Quick play").font(.title2.weight(.heavy))
                // Matches QuickPlayService.
                Text("5 questions\n2–4 players\n~3 min").font(.subheadline.weight(.medium)).opacity(0.85)
            }
            .btTile(.btAction, ink: .btActionInk)
        }
        .buttonStyle(BTTileButtonStyle())
        .accessibilityHint("Jump into a quick match with other players")
    }
}

/// Smaller coloured tile with one action ("Create room").
struct ActionTile: View {
    let title: String
    let icon: String
    let color: Color
    let ink: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: icon).font(.title3.weight(.bold))
                Spacer(minLength: 16)
                Text(title).font(.headline)
            }
            .btTile(color, ink: ink)
        }
        .buttonStyle(BTTileButtonStyle())
    }
}

/// A number about you ("4 days · Your streak").
struct StatTile: View {
    let icon: String
    let value: String
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: icon).font(.title3).foregroundStyle(Color.btWarm)
            Spacer(minLength: 14)
            Text(value).font(.title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7)
            Text(caption).font(.footnote.weight(.medium)).foregroundStyle(Color.btMuted)
        }
        .btTile(.btSurface, ink: .btInk)
    }
}

struct DashboardTournamentRow: View {
    let tournament: TournamentSummary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "trophy.fill")
                    .foregroundStyle(Color.btWarm)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.btWarmTint))
                VStack(alignment: .leading, spacing: 2) {
                    Text(tournament.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btTextDark)
                    Text(tournament.theme.isEmpty ? tournament.time
                                                  : "\(tournament.time) · \(tournament.theme)")
                        .font(.caption)
                        .foregroundStyle(Color.btTextMuted)
                }
                Spacer()
                if tournament.isOpen {
                    Text("Open")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .btButtonFace(.secondary, isSmall: true)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.btSurface)
                    .btSoftShadow()
            )
        }
        .buttonStyle(.plain)
    }
}
