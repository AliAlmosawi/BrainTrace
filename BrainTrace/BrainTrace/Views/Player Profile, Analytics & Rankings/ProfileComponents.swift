//
//  ProfileComponents.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import SwiftUI

// Integration: `btCard()` now lives in TeamTheme.swift (shared with Tournaments).
extension View {
    func btScreenBackground() -> some View {
        self.background(
            LinearGradient(colors: [Color.btBgTop, Color.btBgBottom],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }
}

struct StatBlock: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(Color.btTextDark)
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.btTextMuted)
        }
        .frame(maxWidth: .infinity)
    }
}

struct BadgeTile: View {
    let badge: Achievement

    var body: some View {
        VStack(spacing: 6) {
            BadgeMedal(badge: badge, size: 64)
            Text(badge.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.btTextDark)
            // Several tournaments can give the same title, so say which one.
            Text(badge.place == nil ? badge.rarity.title : badge.detail)
                .font(.caption2)
                .foregroundStyle(Color.btTextMuted)
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .top)
        .background(Color.btSurface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badge.title), \(badge.rarity.title) badge. \(badge.detail)")
    }
}

struct LeaderboardRow: View {
    let ranked: RankedEntry

    var body: some View {
        HStack(spacing: 12) {
            Text(ranked.entry.points > 0 ? "\(ranked.rank)" : "–")
                .accessibilityLabel(ranked.entry.points > 0 ? "Place \(ranked.rank)" : "Not ranked yet")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.btTextMuted)
                .frame(width: 20)
            Text(String(ranked.entry.name.drop { $0 == "@" }.prefix(2)).uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.btPrimary)
                .frame(width: 34, height: 34)
                .background(Color.btMint, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(ranked.entry.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                Text(ranked.entry.subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
            }
            Spacer()
            Text(ranked.entry.points.formatted())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btTextDark)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
