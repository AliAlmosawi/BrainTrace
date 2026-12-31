//
//  EditShowcaseView.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress ("Edit badge showcase")
//  Author: Mujtaba Albeladi (202408648)
//

import SwiftUI

/// Sheet for choosing which unlocked badges are pinned to the showcase.
/// Locked badges are listed with their progress but can't be pinned.
struct EditShowcaseView: View {
    @ObservedObject var viewModel: AchievementsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if viewModel.unlockedAchievements.isEmpty {
                        Text("None yet. Here's what you can earn.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(viewModel.unlockedAchievements) { achievement in
                        Button {
                            viewModel.togglePin(achievement)
                        } label: {
                            unlockedRow(achievement)
                        }
                        .disabled(!viewModel.isPinned(achievement) && !viewModel.canPinMore)
                    }
                } header: {
                    Text("Unlocked · \(viewModel.pinnedIDs.count)/\(viewModel.maxPinned) pinned")
                } footer: {
                    Text("Pin up to \(viewModel.maxPinned) badges. Unpin one to make room for another.")
                }
                .listRowBackground(Color.btSurface)

                Section {
                    ForEach(viewModel.lockedAchievements) { achievement in
                        lockedRow(achievement)
                    }
                } header: {
                    Text("Locked")
                } footer: {
                    Text("Every tournament also has its own gold, silver and bronze badge for 1st, 2nd and 3rd place.")
                }
                .listRowBackground(Color.btSurface)
            }
            .btListStyle()
            .navigationTitle("All badges")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func unlockedRow(_ achievement: Achievement) -> some View {
        HStack(spacing: 12) {
            BadgeMedal(badge: achievement, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(achievement.title)
                    .foregroundStyle(.primary)
                Text("\(achievement.rarity.title) · \(achievement.detail)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: viewModel.isPinned(achievement) ? "pin.fill" : "pin")
                .foregroundStyle(viewModel.isPinned(achievement) ? AchievementTheme.teal : .secondary)
        }
    }

    private func lockedRow(_ achievement: Achievement) -> some View {
        HStack(spacing: 12) {
            BadgeMedal(badge: achievement, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(achievement.title)
                    .foregroundStyle(.secondary)
                Text("\(achievement.rarity.title) · \(achievement.detail)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ProgressView(value: achievement.progressFraction)
                    .tint(AchievementTheme.teal)
            }
            Spacer()
            Text(achievement.progressText)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}
