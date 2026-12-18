import SwiftUI

struct BotPracticeView: View {
    private let totalRounds = 5
    private let botName = "BrainBot"
    private let letters = ["A", "B", "C", "D"]

    @StateObject private var engine = AdaptiveDifficultyEngine()

    @State private var round = 1
    @State private var question = QuestionBank.next(for: .medium)
    @State private var usedIDs: Set<UUID> = []
    @State private var selected: Int?
    @State private var showHint = false
    @State private var hintText: String?
    @State private var loadingHint = false
    @State private var guided = false
    @State private var myScore = 0
    @State private var botScore = 0
    @State private var botGotItRight = false
    @State private var finished = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if finished { summary } else { game }
            }
            .padding()
        }
        .background(Color.btBackground.ignoresSafeArea())
    }

    // MARK: - Game
    private var game: some View {
        VStack(spacing: 16) {
            HStack {
                Text(guided ? "Guided practice" : "Practice match")
                    .font(.headline)
                    .foregroundStyle(Color.btTextDark)
                Spacer()
                chip("Unranked · Untimed")
            }

            Text("Question \(round) of \(totalRounds) · \(question.difficulty.title)")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
            Text("You \(myScore)  •  \(botName) \(botScore)")
                .font(.headline)
                .foregroundStyle(Color.btPrimary)

            Text(question.text)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.btTextDark)
                .multilineTextAlignment(.center)
                .padding(.vertical, 8)

            ForEach(question.options.indices, id: \.self) { i in
                Button {
                    choose(i)
                } label: {
                    HStack(spacing: 12) {
                        Text(letters[i])
                            .font(.headline)
                            .foregroundStyle(Color.btPrimary)
                            .frame(width: 28, height: 28)
                            .background(Color.btMint)
                            .clipShape(Circle())
                        Text(question.options[i])
                            .foregroundStyle(Color.btTextDark)
                        Spacer()
                    }
                    .padding()
                    .background(fill(for: i))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(border(for: i), lineWidth: 1.5)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }

            if selected == nil {
                if showHint || guided {
                    infoCard(title: "💡 AI Hint", text: hintText ?? question.hint)
                }
                Button(loadingHint ? "Thinking..." : "AI Hint") {
                    Task { await loadHint() }
                }
                .buttonStyle(BPSecondaryButtonStyle())
                .disabled(showHint || guided || loadingHint)
                .opacity((showHint || guided || loadingHint) ? 0.5 : 1)
            } else {
                infoCard(title: "Explanation", text: question.explanation)
                Text(botGotItRight ? "\(botName) got it right" : "\(botName) got it wrong")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)
                Text("Next question level: \(engine.current.title)")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)
                Button(round == totalRounds ? "Finish" : "Next") { advance() }
                    .buttonStyle(BPPrimaryButtonStyle())
            }
        }
        .task(id: question.id) {
            if guided { await loadHint() }
        }
    }

    // MARK: - Summary
    private var summary: some View {
        VStack(spacing: 16) {
            Text("Practice finished")
                .font(.title.weight(.bold))
                .foregroundStyle(Color.btTextDark)
            Text("You \(myScore) - \(botScore) \(botName)")
                .font(.headline)
                .foregroundStyle(Color.btPrimary)
            Text(resultText)
                .font(.title2)
                .foregroundStyle(Color.btTextDark)

            if myScore < botScore && !guided {
                infoCard(title: "Tough match?",
                         text: "Try guided practice: hints are shown for you. No pressure, no ranking.")
                Button("Try guided practice") { startMatch(guided: true) }
                    .buttonStyle(BPPrimaryButtonStyle())
            }
            Button("Play again") { startMatch(guided: false) }
                .buttonStyle(BPSecondaryButtonStyle())
        }
    }

    private var resultText: String {
        if myScore > botScore { return "You win!" }
        if myScore == botScore { return "Draw" }
        return "\(botName) wins"
    }

    // MARK: - Pieces
    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.btPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.btMint)
            .clipShape(Capsule())
    }

    private func infoCard(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.btPrimary)
            Text(text)
                .foregroundStyle(Color.btTextDark)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.btMint)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func fill(for i: Int) -> Color {
        guard let s = selected else { return Color.white }
        if i == question.correctIndex { return Color.btMint }
        if i == s { return Color.btStreakBG }
        return Color.white
    }

    private func border(for i: Int) -> Color {
        guard let s = selected else { return Color.btTextMuted.opacity(0.25) }
        if i == question.correctIndex { return Color.btPrimary }
        if i == s { return Color.btStreakText }
        return Color.btTextMuted.opacity(0.25)
    }

    // MARK: - Logic
    private func choose(_ i: Int) {
        guard selected == nil else { return }
        selected = i
        let correct = i == question.correctIndex
        if correct { myScore += 1 }
        engine.record(correct: correct)
        botGotItRight = BotPlayer.answersCorrectly(at: question.difficulty)
        if botGotItRight { botScore += 1 }
    }

    private func advance() {
        if round == totalRounds {
            finished = true
        } else {
            usedIDs.insert(question.id)
            round += 1
            question = QuestionBank.next(for: engine.current, excluding: usedIDs)
            selected = nil
            showHint = false
            hintText = nil
            loadingHint = false
        }
    }

    private func startMatch(guided: Bool) {
        self.guided = guided
        round = 1
        myScore = 0
        botScore = 0
        selected = nil
        showHint = false
        hintText = nil
        loadingHint = false
        finished = false
        usedIDs = []
        // The engine is not reset: the player's level carries over between matches
        question = QuestionBank.next(for: engine.current)
    }

    private func loadHint() async {
        showHint = true
        loadingHint = true
        let q = question
        let text = await HintService.hint(for: q)
        if q.id == question.id {          // ignore late replies for an old question
            hintText = text
            loadingHint = false
        }
    }
}

// MARK: - Button styles (private to this file)
private struct BPPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color.btPrimary.opacity(configuration.isPressed ? 0.8 : 1))
            .clipShape(Capsule())
    }
}

private struct BPSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.btPrimary)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color.btMint.opacity(configuration.isPressed ? 0.7 : 1))
            .clipShape(Capsule())
    }
}

#Preview {
    BotPracticeView()
}
