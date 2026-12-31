//
//  MasteryView.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import SwiftUI

struct MasteryView: View {
    @Bindable var viewModel: ProfileViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("See how you're growing")
                        .btFont(size: 30, weight: .bold)
                        .foregroundStyle(Color.btTextDark)
                    Text("\(viewModel.profile.handle) · Mastery is more than a win rate.")
                        .font(.subheadline)
                        .foregroundStyle(Color.btTextMuted)
                }
                .padding(.top, 8)

                Picker("Period", selection: $viewModel.masteryRange) {
                    ForEach(MasteryRange.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Subject mastery")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("0–100 · Today")
                            .font(.caption2)
                            .foregroundStyle(Color.btTextMuted)
                    }
                    RadarChart(subjects: viewModel.currentMastery)
                    Text(viewModel.masteryChangesText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.btTextMuted)
                }
                .btCard()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Your recent trace")
                            .font(.headline)
                            .foregroundStyle(Color.btTextDark)
                        Spacer()
                        if let gain = viewModel.biggestGainText {
                            Text(gain)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.btPrimary)
                        }
                    }
                    VStack(spacing: 0) {
                        if viewModel.activity.isEmpty {
                            Text("No matches in this period yet. Finish a practice round or a tournament and it shows up here.")
                                .font(.subheadline)
                                .foregroundStyle(Color.btTextMuted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 8)
                        }
                        ForEach(viewModel.activity) { item in
                            HStack(spacing: 12) {
                                Image(systemName: item.icon)
                                    .foregroundStyle(Color.btPrimary)
                                    .frame(width: 36, height: 36)
                                    .background(Color.btMint, in: RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.btTextDark)
                                    Text(item.detail)
                                        .font(.caption)
                                        .foregroundStyle(Color.btTextMuted)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 8)
                            if item.id != viewModel.activity.last?.id { Divider() }
                        }
                    }
                    .btCard()
                }
            }
            .btReadableWidth()
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .btScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.subheadline.weight(.semibold))
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: viewModel.shareText) {
                    Text("Share").font(.subheadline)
                }
                .tint(Color.btPrimary)
            }
        }
    }
}
