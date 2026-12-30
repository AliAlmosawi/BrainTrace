//
//  ResultsDashboardView.swift
//  BrainTrace
//
//  Created by BP-36-201-10 on 12/12/2026.
//

import SwiftUI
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
                                    .btFont(size: 30, weight: .semibold)
                                    .foregroundColor(.btInk)
                                Text(t.title)
                                    .font(.subheadline)
                                    .foregroundColor(.btMuted)
                            }
                            .padding(.top, 8)

                            if results.learnerCount == 0 {
                                Text(t.hasStarted ? "No one has played yet." : "The groups haven't been drawn yet.")
                                    .btFont(size: 14)
                                    .foregroundColor(.btMuted)
                                    .btCard()
                            } else {
                                if !t.isComplete {
                                    Text("Still being played: these are the standings so far.")
                                        .btFont(size: 12)
                                        .foregroundColor(.btWarmText)
                                        .btCard(fill: .btLavenderFill)
                                }
                                PodiumView(standings: results.standings)
                                statRow(t, results)
                                StandingsList(standings: results.standings)
                                accuracyChart(results)

                                Text("Everyone in the draw. Players knocked out later place higher; within a round, by their place in their group.")
                                    .btFont(size: 11)
                                    .foregroundColor(.btMuted)
                            }
                        }
                        .btReadableWidth()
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

    private func statRow(_ t: Tournament, _ results: TournamentResults) -> some View {
        let hardest = results.accuracyPerQuestion.min { $0.value < $1.value }

        return HStack(spacing: 12) {
            statCard(value: "\(results.learnerCount)", caption: "Players")
            statCard(value: "\(t.rounds.count)", caption: t.rounds.count == 1 ? "Round" : "Rounds")
            if let hardest {
                statCard(value: hardest.label,
                         caption: "Hardest · \(Int((hardest.value * 100).rounded()))% correct")
            }
        }
    }

    private func statCard(value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .btFont(size: 20, weight: .semibold)
                .foregroundColor(.btInk)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(caption)
                .btFont(size: 11)
                .foregroundColor(.btMuted)
        }
        .btCard()
    }

    private func accuracyChart(_ results: TournamentResults) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accuracy per question")
                .btFont(size: 16, weight: .semibold)
                .foregroundColor(.btInk)

            Chart {
                ForEach(Array(results.accuracyPerQuestion.enumerated()), id: \.offset) { item in
                    BarMark(
                        x: .value("Question", item.element.label),
                        y: .value("% correct", item.element.value * 100)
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
