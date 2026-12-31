//
//  TieBreakerView.swift
//  BrainTrace
//
//  Feature #9 – Tie Breaker (Figma 14 · 01 offer, 03 victory)
//  Author: Mujtaba Albeladi (202408648)
//
//  Flow: tied result → optional Extra Chance (bottom sheet) → sudden-death rounds
//  → result → badge unlock (bottom sheet). Declining keeps the shared place.
//

import SwiftUI

struct TieBreakerView: View {
    @StateObject private var viewModel: TieBreakerViewModel
    @State private var isConfirmingExit = false
    @State private var isShowingBadge = false
    @State private var isShowingReview = false
    @Environment(\.dismiss) private var dismiss

    init(match: TiedMatch) {
        _viewModel = StateObject(wrappedValue: TieBreakerViewModel(match: match))
    }

    /// Integration (#3): the quiz room keeps the view model, so the tie-breaker
    /// carries on if the player goes back to the room results and opens it again.
    init(viewModel: TieBreakerViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    private var isInProgress: Bool {
        viewModel.phase == .question || viewModel.phase == .roundResult
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch viewModel.phase {
                case .offer, .keptTie:
                    tiedResult
                case .question:
                    SuddenDeathQuestionView(viewModel: viewModel)
                case .roundResult:
                    RoundResultView(viewModel: viewModel)
                case .finished:
                    finalResult
                }
            }
            .btReadableWidth()
            .padding(20)
        }
        .background(AchievementTheme.background.ignoresSafeArea())
        .confetti(trigger: viewModel.phase == .finished && viewModel.outcome?.winner == .player)   // A6
        .navigationTitle("Brain Trace")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isInProgress)
        .toolbar {
            if isInProgress {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Exit") { isConfirmingExit = true }
                }
            }
        }
        // Leaving mid tie-breaker needs confirmation (rubric: leaving a match asked for none).
        .alert("Are you sure you want to quit?", isPresented: $isConfirmingExit) {   // centred (dialogs were anchored at the top)
            Button("Cancel", role: .cancel) { }
            Button("Quit", role: .destructive) { viewModel.forfeit() }
        } message: {
            Text("Leaving now counts as a loss, and \(viewModel.match.opponentName) takes first place.")
        }
        // 01 · Extra Chance offer as a real bottom sheet over the tied result.
        .sheet(isPresented: Binding(get: { viewModel.phase == .offer }, set: { _ in })) {
            ExtraChanceSheet(viewModel: viewModel)
                .presentationDetents([.large])      // full height, so "Keep the tie" is visible too
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled()
        }
        // 03 · Badge unlock as a bottom sheet over the result.
        .sheet(isPresented: $isShowingBadge) {
            BadgeUnlockedSheet(viewModel: viewModel) {
                isShowingBadge = false
                isShowingReview = true
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .navigationDestination(isPresented: $isShowingReview) {
            TieBreakerReviewView(rounds: viewModel.rounds, opponentName: viewModel.match.opponentName)
        }
        .onChange(of: viewModel.phase) { _, newPhase in
            if newPhase == .finished && !viewModel.newlyUnlocked.isEmpty {
                isShowingBadge = true
            }
        }
    }

    // MARK: - Tied result (behind the offer sheet, and after "Keep the tie")

    private var tiedResult: some View {
        let match = viewModel.match
        return VStack(alignment: .leading, spacing: 16) {
            Text(viewModel.phase == .keptTie ? "Shared first place" : "Too close to call")
                .font(.largeTitle.weight(.bold))
            Text("\(match.subject.rawValue) · \(match.questionsTotal) of \(match.questionsTotal) complete")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                Text("\(match.points) = \(match.points)")
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                Text("You + \(match.opponentName) · Shared first place")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 20))

            if viewModel.phase == .keptTie {
                Text(viewModel.notice.map { "\($0) You and \(match.opponentName) share first place." }
                     ?? "You kept the tie, so you and \(match.opponentName) share first place. No bonus points were played for.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                tbPrimaryButton("Done") { dismiss() }
            }
        }
    }

    // MARK: - 03 · Final result

    private var finalResult: some View {
        let match = viewModel.match
        let outcome = viewModel.outcome

        let title: String
        switch outcome?.winner {
        case .player:   title = "A well-earned first"
        case .opponent: title = "So close"
        case nil:       title = "Still level"
        }

        return VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.largeTitle.weight(.bold))
            Text("\(match.subject.rawValue) · \(match.questionsTotal) questions + Sudden Death Bonus")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                switch outcome?.winner {
                case .player:
                    Text("1st · \(viewModel.playerFinalPoints.formatted()) points")
                        .font(.title.weight(.semibold))
                    Text(standings(second: "\(match.opponentName) · \(viewModel.opponentFinalPoints)"))
                case .opponent:
                    Text("2nd · \(viewModel.playerFinalPoints.formatted()) points")
                        .font(.title.weight(.semibold))
                    Text(standings(first: "\(match.opponentName) · \(viewModel.opponentFinalPoints.formatted())"))
                case nil:
                    Text("Shared 1st · \(match.points.formatted()) points")
                        .font(.title.weight(.semibold))
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 20))

            if let outcome {
                Label(outcome.decidedBy, systemImage: "checkmark.seal")
                    .font(.subheadline)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AchievementTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
            }

            if !viewModel.newlyUnlocked.isEmpty {
                tbSecondaryButton("Show unlocked badge") { isShowingBadge = true }
            }
            if !viewModel.rounds.isEmpty {
                tbSecondaryButton("Review all answers") { isShowingReview = true }
            }
            tbPrimaryButton("Done") { dismiss() }
        }
    }

    private func standings(first: String? = nil, second: String? = nil) -> String {
        var parts: [String] = []
        if let first { parts.append("1st \(first)") }
        if let second { parts.append("2nd \(second)") }
        if let third = viewModel.match.thirdPlace { parts.append("3rd \(third)") }
        return parts.joined(separator: "  /  ")
    }
}

// MARK: - 01 · Extra Chance sheet

struct ExtraChanceSheet: View {
    @ObservedObject var viewModel: TieBreakerViewModel

    var body: some View {
        let match = viewModel.match

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("TIED FOR FIRST · \(match.points) POINTS")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btWarm)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.btWarm.opacity(0.12), in: Capsule())

                Text("One more chance to shine")
                    .font(.title2.weight(.bold))
                Text("You and \(match.opponentName) finished on equal points. Choose Extra Chance to settle it together.")
                    .font(.subheadline)

                VStack(alignment: .leading, spacing: 8) {
                    Label("Sudden Death Bonus", systemImage: "bolt")
                        .font(.headline)
                    Text("Up to \(viewModel.maxRounds) \(match.subject.rawValue) questions · \(Int(viewModel.timeLimit)) seconds each · +\(TieBreakerRules.bonusPoints) match points to the winner")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Correct beats incorrect. If both are correct, the faster answer wins. If neither wins a round, a new question follows. After \(viewModel.maxRounds) rounds, the quicker total time on correct answers wins.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("The bonus counts for this match's score, not for XP or the rankings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(AchievementTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))

                if viewModel.isWaitingForOpponent {
                    // Room: you said ready, the other player hasn't chosen yet.
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Waiting for \(match.opponentName)…")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(AchievementTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                } else {
                    tbPrimaryButton("Extra Chance · I'm ready") { viewModel.acceptExtraChance() }
                }

                Text((viewModel.opponentStatusText ?? "\(match.opponentName) is ready")
                     + (match.thirdPlace.map { " · \($0) finished third" } ?? ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)

                tbSecondaryButton("Keep the tie · Finish") { viewModel.keepTie() }
            }
            .btReadableWidth()
            .padding(20)
        }
    }
}

// MARK: - 03 · Badge unlocked sheet

struct BadgeUnlockedSheet: View {
    @ObservedObject var viewModel: TieBreakerViewModel
    let onReview: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ForEach(viewModel.newlyUnlocked) { badge in
                    VStack(spacing: 10) {
                        BadgeReveal(badge: badge)
                        RarityPill(badge: badge)
                        Text("NEW BADGE UNLOCKED")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AchievementTheme.accent)
                        Text(badge.title)
                            .font(.title2.weight(.bold))
                        Text(badge.detail)
                            .font(.subheadline.weight(.medium))
                        Text("Evidence: \(viewModel.evidence(for: badge))")
                            .font(.footnote)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(AchievementTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                        tbPrimaryButton("Add to badge showcase") { viewModel.addToShowcase(badge) }
                    }
                }

                if let summary = bonusSummary {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let message = viewModel.showcaseMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(AchievementTheme.accent)
                }
                tbSecondaryButton("Review all answers", action: onReview)
            }
            .btReadableWidth()
            .padding(20)
        }
    }

    /// e.g. "Bonus won: you 5.2s · Maya 8.1s · Both correct"
    private var bonusSummary: String? {
        guard let round = viewModel.rounds.last else { return nil }
        let you = round.player.choice == nil ? "no answer" : String(format: "%.1fs", round.player.time)
        let them = round.opponent.choice == nil ? "no answer" : String(format: "%.1fs", round.opponent.time)
        let bothCorrect = round.player.isCorrect(for: round.question) && round.opponent.isCorrect(for: round.question)
        return "Deciding round: you \(you) · \(viewModel.match.opponentName) \(them)" + (bothCorrect ? " · Both correct" : "")
    }
}

// MARK: - Shared buttons

func tbPrimaryButton(_ title: String, action: @escaping () -> Void) -> some View {
    Button(title, action: action)
        .buttonStyle(BTPrimaryButtonStyle())
}

func tbSecondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
    Button(title, action: action)
        .buttonStyle(BTSecondaryButtonStyle())
}

#Preview {
    NavigationStack {
        TieBreakerView(match: .sample)
    }
}
