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

struct QuickPlayCard: View {
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Quick play")
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(Color.btTextDark)
                Spacer()
                Image(systemName: "drop.fill")
                    .font(.title2)
                    .foregroundStyle(Color.btPrimary.opacity(0.4))
                    .accessibilityHidden(true)
            }
            Text("Jump into a quick match with other players.")
                .font(.headline)
                .foregroundStyle(Color.btTextDark)
            // Matches QuickPlayService: 5 questions · 2–4 curious minds · ~3 min
            QuickPlayInfoChips()

            Button(action: action) {
                Label("Quick play", systemImage: "play.fill")
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.btSurface)
                .shadow(color: .btShadow, radius: 18, y: 10)
        )
    }
}

/// "5 questions", "2–4 curious minds", "~3 min" as small chips (two rows when narrow).
struct QuickPlayInfoChips: View {
    private let items = [("questionmark.circle.fill", "5 questions"),
                         ("person.2.fill", "2–4 curious minds"),
                         ("clock.fill", "~3 min")]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { chips(items) }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) { chips(Array(items.prefix(2))) }
                HStack(spacing: 6) { chips(Array(items.suffix(1))) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Sand-coral in Light mode, sea tint in Dark mode (as in the chosen samples).
    private let chipFill = Color(light: Color(red: 0.99, green: 0.90, blue: 0.82),
                                 dark: Color(red: 0.10, green: 0.23, blue: 0.31))

    private func chips(_ list: [(String, String)]) -> some View {
        ForEach(list, id: \.1) { item in
            Label(item.1, systemImage: item.0)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.btTextDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(chipFill, in: Capsule())
                .fixedSize()
        }
    }
}

struct CircleActionButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon ?? (title.hasPrefix("Join") ? "number" : "plus"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Color.btPrimary))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.btSurface)
                    .btSoftShadow(radius: 8)
            )
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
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
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.btPrimary))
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
