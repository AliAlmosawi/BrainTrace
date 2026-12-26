//
//  RankingRulesView.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import SwiftUI

struct RankingRulesView: View {
    @Environment(\.dismiss) private var dismiss

    /// e.g. "DECEMBER SEASON · ENDS IN 5 DAYS" – a season is one calendar month.
    private var seasonBanner: String {
        let calendar = Calendar.current
        let now = Date()
        let month = now.formatted(.dateTime.month(.wide)).uppercased()
        guard let end = calendar.dateInterval(of: .month, for: now)?.end else { return "\(month) SEASON" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: end).day ?? 0
        switch days {
        case ...1: return "\(month) SEASON · ENDS TODAY"
        default:   return "\(month) SEASON · ENDS IN \(days) DAYS"
        }
    }

    private let rules: [(title: String, body: String, highlighted: Bool)] = [
        ("Ranked matches earn season points",
         "Ranked match points contribute to your season standing.", false),
        ("Practice is always unranked",
         "AI Practice Match gives you room to learn. It does not change your ranking or season points.", true),
        ("Equal points share a place",
         "Learners with the same points receive the same rank. A tie does not mean you need to play again.", false),
        ("Choose who and when",
         "Global rankings compare all players using season points. This month selects the ranking period.", false)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Progress, fairly ranked")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(Color.btTextDark)
                    Text("How the Brain Trace rankings work")
                        .font(.subheadline)
                        .foregroundStyle(Color.btTextMuted)
                }
                .padding(.top, 8)

                Text(seasonBanner)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.btPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.btMint, in: Capsule())

                ForEach(rules, id: \.title) { rule in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rule.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text(rule.body)
                            .font(.caption)
                            .foregroundStyle(Color.btTextMuted)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(rule.highlighted ? Color.btMint : Color.white,
                                in: RoundedRectangle(cornerRadius: 18))
                }

                Button { dismiss() } label: {
                    Text("Back to rankings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.btPrimary, in: RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .btScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.subheadline.weight(.semibold))
            }
        }
    }
}
