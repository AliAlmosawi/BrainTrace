//
//  SuddenDeathViews.swift
//  BrainTrace
//
//  Feature #9 – Tie Breaker (Figma 14 · 02 Sudden death)
//  Author: Mujtaba Albeladi (202408648)
//

import SwiftUI

private let optionLetters = ["A", "B", "C", "D"]

// MARK: - 02 · Sudden-death question

struct SuddenDeathQuestionView: View {
    @ObservedObject var viewModel: TieBreakerViewModel

    var body: some View {
        let match = viewModel.match

        VStack(alignment: .leading, spacing: 16) {
            Text("One clear conclusion")
                .font(.largeTitle.weight(.bold))
            Text("Bonus question · You vs \(match.opponentName) · Round \(viewModel.roundNumber) of \(viewModel.maxRounds)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack {
                chip("You · \(match.points)")
                chip("\(match.opponentName) · \(match.points)")
                Spacer()
                Text("+\(TieBreakerRules.bonusPoints)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btWarm)
            }

            HStack {
                chip("SUDDEN DEATH · \(match.subject.rawValue.uppercased())")
                Spacer()
                Text(viewModel.timerText)
                    .font(.title3.monospacedDigit().weight(.semibold))
                    .foregroundStyle(viewModel.remaining <= 5 ? Color.btDanger : Color.btInk)
            }

            ProgressView(value: viewModel.remaining, total: viewModel.timeLimit)
                .tint(viewModel.remaining <= 5 ? Color.btDanger : AchievementTheme.teal)

            if let question = viewModel.currentQuestion {
                Text(question.text)
                    .font(.title3.weight(.semibold))
                Text("One question. Accuracy first, then speed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(question.options.indices, id: \.self) { index in
                    optionButton(index: index, text: question.options[index])
                }
            }

            Label(viewModel.opponentHasAnswered ? "\(match.opponentName) has locked in an answer"
                                                : "\(match.opponentName) is thinking…",
                  systemImage: viewModel.opponentHasAnswered ? "checkmark.circle.fill" : "hourglass")
                .font(.footnote)
                .foregroundStyle(.secondary)

            if viewModel.isWaitingForOpponent {
                // Room: your answer is in, the other player is still answering.
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Answer locked in · waiting for \(match.opponentName)")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(AchievementTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
            } else {
                tbPrimaryButton("Lock in answer") { viewModel.lockInAnswer() }
                    .disabled(viewModel.selectedChoice == nil)
                    .opacity(viewModel.selectedChoice == nil ? 0.5 : 1)
            }
        }
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(AchievementTheme.teal)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(AchievementTheme.teal.opacity(0.1), in: Capsule())
    }

    private func optionButton(index: Int, text: String) -> some View {
        let isSelected = viewModel.selectedChoice == index
        return Button {
            viewModel.selectedChoice = index
        } label: {
            HStack(spacing: 16) {
                Text(optionLetters.indices.contains(index) ? optionLetters[index] : "")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AchievementTheme.teal)
                Text(text)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer()
            }
            .padding(16)
            .frame(minHeight: 52)
            .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? AchievementTheme.teal : Color.btMuted.opacity(0.2),
                            lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isWaitingForOpponent)     // no changes after locking in
    }
}

// MARK: - Result of one round

struct RoundResultView: View {
    @ObservedObject var viewModel: TieBreakerViewModel

    var body: some View {
        if let round = viewModel.lastRound {
            VStack(alignment: .leading, spacing: 16) {
                Text(headline(for: round))
                    .font(.largeTitle.weight(.bold))
                Text("Round \(round.number) of \(viewModel.maxRounds)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(round.question.text)
                    .font(.headline)
                Text("Correct answer: \(round.question.options[round.question.correctIndex])")
                    .font(.subheadline)
                    .foregroundStyle(AchievementTheme.accent)

                AnswerRow(name: "You", answer: round.player, question: round.question)
                AnswerRow(name: viewModel.match.opponentName, answer: round.opponent, question: round.question)

                Label(round.verdict.reason, systemImage: round.verdict.winner == nil ? "arrow.triangle.2.circlepath" : "flag.checkered")
                    .font(.subheadline)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AchievementTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))

                tbPrimaryButton(viewModel.isDecided ? "See result" : "Next round") {
                    viewModel.continueAfterRound()
                }
                if let deadline = viewModel.autoContinueDeadline {
                    // Room: both phones move on together.
                    // min: the deadline can already be over when you come back to the app.
                    Text(timerInterval: min(Date(), deadline)...deadline, countsDown: true)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Continues automatically")
                }
            }
        }
    }

    private func headline(for round: CompletedRound) -> String {
        switch round.verdict.winner {
        case .player:   return "You take it"
        case .opponent: return "\(viewModel.match.opponentName) takes it"
        case nil:       return round.number < viewModel.maxRounds ? "Still level" : "Level after \(viewModel.maxRounds)"
        }
    }
}

/// One player's answer in a round: correct / wrong / no answer, plus time.
struct AnswerRow: View {
    let name: String
    let answer: RoundAnswer
    let question: TieBreakerQuestion

    var body: some View {
        let correct = answer.isCorrect(for: question)
        let symbol = answer.choice == nil ? "clock.badge.xmark" : (correct ? "checkmark.circle.fill" : "xmark.circle.fill")
        let color: Color = answer.choice == nil ? .secondary : (correct ? AchievementTheme.teal : Color.btDanger)
        let choiceText = answer.choice.map { question.options[$0] } ?? "No answer – time ran out"

        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
                Text(choiceText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(String(format: "%.1fs", answer.time))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Review all answers

struct TieBreakerReviewView: View {
    let rounds: [CompletedRound]
    let opponentName: String

    var body: some View {
        List {
            ForEach(rounds) { round in
                Section("Round \(round.number)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(round.question.text)
                            .font(.subheadline.weight(.semibold))
                        Text("Correct: \(round.question.options[round.question.correctIndex])")
                            .font(.caption)
                            .foregroundStyle(AchievementTheme.accent)
                    }
                    AnswerRow(name: "You", answer: round.player, question: round.question)
                        .listRowInsets(EdgeInsets())
                    AnswerRow(name: opponentName, answer: round.opponent, question: round.question)
                        .listRowInsets(EdgeInsets())
                    Text(round.verdict.reason)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.btSurface)
            }
        }
        .btListStyle()
        .navigationTitle("All answers")
        .navigationBarTitleDisplayMode(.inline)
    }
}
