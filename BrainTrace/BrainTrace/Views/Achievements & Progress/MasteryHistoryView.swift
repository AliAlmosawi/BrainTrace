//
//  MasteryHistoryView.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress (Figma 15 · 02 Mastery history)
//  Author: Mujtaba Albeladi (202408648)
//

import SwiftUI

struct MasteryHistoryView: View {
    @ObservedObject var viewModel: AchievementsViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                Picker("Period", selection: $viewModel.selectedPeriod) {
                    ForEach(MasteryPeriod.allCases) { period in
                        Text(period.rawValue).tag(period)
                    }
                }
                .pickerStyle(.segmented)

                masteryCard
                traceSection
            }
            .btReadableWidth()
            .padding(20)
        }
        .background(AchievementTheme.background.ignoresSafeArea())
        .navigationTitle("Brain Trace")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("See how you're growing")
                .font(.title.weight(.bold))
            Text("\(viewModel.username) · Mastery is more than a win rate.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var masteryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Subject mastery")
                    .font(.headline)
                Spacer()
                Text("0–100 · Today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if viewModel.records.isEmpty {
                Text("No matches yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                RadarChartView(scores: viewModel.masteryScores)
                    .frame(height: 240)
            }

            Text(viewModel.masteryChangesText)
                .font(.subheadline.weight(.medium))
            Text(viewModel.periodRangeText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 20))
    }

    private var traceSection: some View {
        let trace = viewModel.recentTrace      // worked out once, not for every row
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Your recent trace")
                    .font(.title3.weight(.semibold))
                Spacer()
                if let gain = viewModel.biggestGainText {
                    Text(gain)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AchievementTheme.accent)
                }
            }

            VStack(spacing: 0) {
                if trace.isEmpty {
                    Text("No matches in this period yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                ForEach(trace) { entry in
                    if entry.isBadge {
                        TraceRow(entry: entry)      // a badge has no match details to open
                    } else {
                        NavigationLink {
                            if let record = viewModel.record(for: entry) {
                                MatchDetailView(record: record, entry: entry)
                            }
                        } label: {
                            TraceRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                    }
                    if entry.id != trace.last?.id {
                        Divider().padding(.leading, 56)
                    }
                }
            }
            .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}

/// One match, or a badge that was unlocked, in the recent trace list.
struct TraceRow: View {
    let entry: TraceEntry

    private var iconName: String {
        if let badgeIcon = entry.badgeIcon { return badgeIcon }
        if entry.masteryChange > 0 { return "arrow.up.right" }
        if entry.masteryChange < 0 { return "arrow.down.right" }
        return "minus"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: iconName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AchievementTheme.teal)
                .frame(width: 30, height: 30)
                .background(AchievementTheme.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title)
                    .font(.subheadline.weight(.semibold))
                Text(entry.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !entry.isBadge {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 8)
            }
        }
        .padding(14)
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack {
        MasteryHistoryView(viewModel: AchievementsViewModel())
    }
}
