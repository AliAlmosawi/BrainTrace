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
        VStack(alignment: .leading, spacing: 6) {
            Text("Your next aha starts here.")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
            Text("10 questions · 2–4 curious minds · ~5 min")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))

            Button(action: action) {
                Label("Quick play", systemImage: "bolt")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Color.btPrimary, in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(.top, 8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.btDeep, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct CircleActionButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btPrimary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(.white, in: RoundedRectangle(cornerRadius: 14))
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
                Image(systemName: "trophy")
                    .foregroundStyle(Color.btPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.btMint, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(tournament.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btTextDark)
                    Text("\(tournament.time) · \(tournament.theme)")
                        .font(.caption)
                        .foregroundStyle(Color.btTextMuted)
                }
                Spacer()
                if tournament.isOpen {
                    Text("Open")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.btPrimary)
                }
            }
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

