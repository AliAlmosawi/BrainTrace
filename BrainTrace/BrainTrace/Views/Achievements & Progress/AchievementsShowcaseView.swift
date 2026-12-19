//
//  AchievementsShowcaseView.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress (Figma 15 · 01 Showcase)
//  Author: Mujtaba Albeladi (202408648)
//

import SwiftUI

struct AchievementsShowcaseView: View {
    @StateObject private var viewModel = AchievementsViewModel()
    @State private var isEditingShowcase = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if viewModel.isLoading && viewModel.records.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else if let message = viewModel.errorMessage {
                    errorState(message)
                } else if viewModel.records.isEmpty {
                    emptyState
                } else {
                    levelCard
                    showcaseSection
                    buttons
                }
            }
            .padding(20)
        }
        .background(AchievementTheme.background.ignoresSafeArea())
        .navigationTitle("Brain Trace")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Reload on every visit so new matches (e.g. a tie-breaker) show up.
            await viewModel.load()
        }
        .sheet(isPresented: $isEditingShowcase) {
            EditShowcaseView(viewModel: viewModel)
        }
    }

    // MARK: - Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ACHIEVEMENTS & PROGRESS")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AchievementTheme.accent)
            Text("Small wins add up.")
                .font(.largeTitle.weight(.bold))
            Text("\(viewModel.playerName), here's the progress behind your play.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Try again") {
                Task { await viewModel.load() }
            }
            .buttonStyle(.borderedProminent)
            .tint(AchievementTheme.teal)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.largeTitle)
                .foregroundStyle(AchievementTheme.teal)
            Text("No matches yet")
                .font(.headline)
            Text("Play your first match to start earning XP and badges.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var levelCard: some View {
        let xpIntoLevel = viewModel.experience % 300

        return VStack(alignment: .leading, spacing: 10) {
            Text("LEVEL \(viewModel.level) · \(viewModel.levelTitle.uppercased())")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
            Text(viewModel.streakHeadline)
                .font(.title.weight(.bold))
                .foregroundStyle(.white)
            Text("\(viewModel.matchesPlayed) matches played · \(viewModel.accuracyPercent)% accuracy")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))

            ProgressView(value: Double(xpIntoLevel), total: 300)
                .tint(.white)
            Text("\(xpIntoLevel)/300 XP to level \(viewModel.level + 1)")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AchievementTheme.deepTeal, in: RoundedRectangle(cornerRadius: 20))
    }

    private var showcaseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Your showcase")
                    .font(.title3.weight(.semibold))
                Spacer()
                Text("\(viewModel.unlockedAchievements.count) of \(viewModel.achievements.count) unlocked")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if viewModel.showcase.isEmpty {
                Text("Pin up to \(viewModel.maxPinned) badges to show them here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 16))
            } else {
                ForEach(viewModel.showcase) { achievement in
                    ShowcaseBadgeRow(achievement: achievement)
                }
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            NavigationLink {
                MasteryHistoryView(viewModel: viewModel)
            } label: {
                Text("View mastery history")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(AchievementTheme.teal, in: RoundedRectangle(cornerRadius: 16))
            }

            Button {
                isEditingShowcase = true
            } label: {
                Text("Edit badge showcase")
                    .font(.headline)
                    .foregroundStyle(AchievementTheme.teal)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}

/// One pinned badge in the showcase list.
struct ShowcaseBadgeRow: View {
    let achievement: Achievement

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: achievement.iconName)
                .font(.title3)
                .foregroundStyle(AchievementTheme.teal)
                .frame(width: 40, height: 40)
                .background(AchievementTheme.teal.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(achievement.title)
                    .font(.headline)
                Text(achievement.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    NavigationStack {
        AchievementsShowcaseView()
    }
}
