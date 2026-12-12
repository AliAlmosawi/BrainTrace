//
//  FeatureDemoHubView.swift
//  BrainTrace
//
//  Features #9 and #10 – temporary start screen
//  Author: Mujtaba Albeladi (202408648)
//
//  TEMPORARY: opens Achievements & Progress (#10) and Tie Breaker (#9) until they are
//  reached through the app's real navigation: Achievements from the Profile tab (#11),
//  and Tie Breaker from a tied result in Match Results (#5) / Tournaments (#4).
//  Remove this file when the branches are merged.
//

import SwiftUI

struct FeatureDemoHubView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("FEATURES #9 & #10")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AchievementTheme.accent)
                    Text("Progress and tie-breakers")
                        .font(.largeTitle.weight(.bold))
                    Text("Open a feature to try it. Results from the tie-breaker show up in your achievements.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                NavigationLink {
                    AchievementsShowcaseView()
                } label: {
                    hubCard(icon: "rosette",
                            title: "Achievements & Progress",
                            detail: "Level, streak, badges and subject mastery")
                }
                .buttonStyle(.plain)

                NavigationLink {
                    TieBreakerView(match: .sample)
                } label: {
                    hubCard(icon: "bolt",
                            title: "Tie Breaker",
                            detail: "A tied match: you and Maya on 920 points")
                }
                .buttonStyle(.plain)

                Text("Temporary start screen. In the full app, Achievements opens from the Profile tab and the tie-breaker starts when a match ends level.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .background(AchievementTheme.background.ignoresSafeArea())
        .navigationTitle("Brain Trace")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func hubCard(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(AchievementTheme.teal)
                .frame(width: 44, height: 44)
                .background(AchievementTheme.teal.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(16)
        .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    NavigationStack {
        FeatureDemoHubView()
    }
}
