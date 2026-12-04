import SwiftUI

struct BotPracticeView: View {
    private let totalRounds = 5
    private let botName = "BrainBot"
    private let letters = ["A", "B", "C", "D"]

    @State private var round = 1
    @State private var question = QuestionBank.next(for: .medium)
    @State private var selected: Int?
    @State private var showHint = false
    @State private var guided = false
    @State private var myScore = 0
    @State private var botScore = 0
    @State private var botGotItRight = false
    @State private var finished = false
    @State private var usedIDs: Set<UUID> = []
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if finished { summary } else { game }
            }
            .padding()
        }
    }

    // MARK: - Game
    private var game: some View {
        VStack(spacing: 16) {
            HStack {
                Text(guided ? "Guided practice" : "Practice match")
                    .font(.headline)
                Spacer()
                Text("Unranked · Untimed")
                    .font(.caption)
            }
            Text("Question \(round) of \(totalRounds)")
                .font(.subheadline)
            Text("You \(myScore)  •  \(botName) \(botScore)")
                .font(.headline)

            Text(question.text)
                .font(.title3)
                .multilineTextAlignment(.center)

            ForEach(question.options.indices, id: \.self) { i in
                Button {
                    choose(i)
                } label: {
                    Text("\(letters[i])   \(question.options[i])")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(background(for: i))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(selected != nil)
            }

            if selected == nil {
                if showHint || guided {
                    infoCard(title: "💡 AI Hint", text: question.hint)
                }
                Button("AI Hint") { showHint = true }
                    .buttonStyle(.bordered)
                    .disabled(showHint || guided)
            } else {
                infoCard(title: "Explanation", text: question.explanation)
                Text(botGotItRight ? "\(botName) got it right" : "\(botName) got it wrong")
                    .font(.subheadline)
                Button(round == totalRounds ? "Finish" : "Next") { advance() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    // MARK: - Summary
    private var summary: some View {
        VStack(spacing: 16) {
            Text("Practice finished").font(.title)
            Text("You \(myScore) - \(botScore) \(botName)")
                .font(.headline)
            Text(resultText).font(.title2)

            if myScore < botScore && !guided {
                infoCard(title: "Tough match?",
                         text: "Try guided practice: hints are shown for you. No pressure, no ranking.")
                Button("Try guided practice") { startMatch(guided: true) }
                    .buttonStyle(.borderedProminent)
            }
            Button("Play again") { startMatch(guided: false) }
                .buttonStyle(.bordered)
        }
    }

    private var resultText: String {
        if myScore > botScore { return "You win!" }
        if myScore == botScore { return "Draw" }
        return "\(botName) wins"
    }

    // MARK: - Pieces
    private func infoCard(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.gray.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func background(for i: Int) -> Color {
        guard let s = selected else { return Color.gray.opacity(0.15) }
        if i == question.correctIndex { return Color.green.opacity(0.35) }
        if i == s { return Color.red.opacity(0.35) }
        return Color.gray.opacity(0.15)
    }

    // MARK: - Logic
    private func choose(_ i: Int) {
        selected = i
        if i == question.correctIndex { myScore += 1 }
        botGotItRight = Bool.random()   // placeholder, Feature 7 will tie this to difficulty
        if botGotItRight { botScore += 1 }
    }

    private func advance() {
        if round == totalRounds {
            finished = true
        } else {
            round += 1
            usedIDs.insert(question.id)
            question = QuestionBank.next(for: .medium, excluding: usedIDs)
            selected = nil
            showHint = false
        }
    }

    private func startMatch(guided: Bool) {
        self.guided = guided
        round = 1
        myScore = 0
        botScore = 0
        selected = nil
        showHint = false
        finished = false
        usedIDs = []
        question = QuestionBank.next(for: .medium)
    }
}

#Preview {
    BotPracticeView()
}
