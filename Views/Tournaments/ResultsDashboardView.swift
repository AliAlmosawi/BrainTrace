//
//  ResultsDashboardView.swift
//  BrainTrace
//
//  Created by BP-36-201-10 on 12/12/2026.
//

import SwiftUI
import Combine
import Charts


struct ResultsDashboardView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: { dismiss() })

                if let t = store.tournament(tournamentID) {
                    let results = store.results(for: t)

                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Results")
                                    .font(.system(size: 30, weight: .semibold))
                                    .foregroundColor(.btInk)
                                Text(t.title)
                                    .font(.subheadline)
                                    .foregroundColor(.btMuted)
                            }
                            .padding(.top, 8)

                            if results.learnerCount == 0 {
                                Text("No one has finished this tournament yet.")
                                    .font(.system(size: 14))
                                    .foregroundColor(.btMuted)
                                    .btCard()
                            } else {
                                statRow(results)
                                standingsCard(results)
                                scoreChart(results)
                                accuracyChart(results)

                                Text("Based on every account that finished this tournament.")
                                    .font(.system(size: 11))
                                    .foregroundColor(.btMuted)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    /// A3: the full standings, winner first.
    private func standingsCard(_ results: TournamentResults) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Standings")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.btInk)
            ForEach(results.standings) { standing in
                HStack(spacing: 12) {
                    Image(systemName: standing.rank == 1 ? "trophy.fill" : "\(min(standing.rank, 50)).circle")
                        .foregroundColor(standing.rank == 1 ? .btWarm : .btMuted)
                        .frame(width: 24)
                        .accessibilityLabel("Place \(standing.rank)")
                    Text(standing.name)
                        .font(.system(size: 14, weight: standing.isYou ? .semibold : .regular))
                        .foregroundColor(.btInk)
                    Spacer()
                    Text("\(standing.correct)/\(results.totalQuestions) · \(standing.points.formatted())")
                        .font(.system(size: 13).monospacedDigit())
                        .foregroundColor(.btMuted)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .btCard()
    }

    private func statRow(_ results: TournamentResults) -> some View {
        let hardest = results.accuracyPerQuestion.enumerated().min { $0.element < $1.element }

        return HStack(spacing: 12) {
            statCard(value: "\(results.learnerCount)", caption: "Learners")
            statCard(value: String(format: "%.1f / %d", results.averageCorrect, results.totalQuestions),
                     caption: "Average score")
            if let hardest {
                statCard(value: "Q\(hardest.offset + 1)",
                         caption: "Hardest · \(Int((hardest.element * 100).rounded()))% correct")
            }
        }
    }

    private func statCard(value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.btInk)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(caption)
                .font(.system(size: 11))
                .foregroundColor(.btMuted)
        }
        .btCard()
    }

    private func scoreChart(_ results: TournamentResults) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How scores were spread")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.btInk)

            Chart(results.scoreBuckets) { bucket in
                BarMark(
                    x: .value("Correct answers", String(bucket.correct)),
                    y: .value("Learners", bucket.learners)
                )
                .foregroundStyle(Color.btButtonGreen)
            }
            .chartXAxisLabel("Correct answers")
            .chartYAxisLabel("Learners")
            .frame(height: 200)
        }
        .btCard()
    }

    private func accuracyChart(_ results: TournamentResults) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accuracy per question")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.btInk)

            Chart {
                ForEach(Array(results.accuracyPerQuestion.enumerated()), id: \.offset) { item in
                    BarMark(
                        x: .value("Question", "Q\(item.offset + 1)"),
                        y: .value("% correct", item.element * 100)
                    )
                    .foregroundStyle(Color.btButtonGreen)
                }
            }
            .chartYScale(domain: 0...100)
            .chartYAxisLabel("% correct")
            .frame(height: 200)
        }
        .btCard()
    }
}
