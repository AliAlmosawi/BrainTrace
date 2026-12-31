import SwiftUI

struct PracticeRecommendationView: View {
    @ObservedObject var engine: AdaptiveDifficultyEngine
    @ObservedObject var progress: PracticeProgress
    var onStartPractice: () -> Void = {}
    private let learning = LearningStore.shared

    private let levels: [Difficulty] = [.easy, .medium, .hard, .expert]
    private let letters = ["A", "B", "C", "D"]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                levelCard
                subjectsCard
                performanceCard
                recommendationCard
                if let missed = progress.missed.last {
                    feedbackCallout(missed)
                }
            }
            .btReadableWidth()
            .padding(20)
        }
        .background(PracticeBackground().ignoresSafeArea())
        .navigationTitle("Guided feedback")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Header
    private var header: some View {
        HStack {
            Text("Your level")
                .font(.headline)
                .foregroundStyle(Color.btTextDark)
            Spacer()
            PracticeChip(text: "Level: \(engine.current.title)")
            PracticeChip(text: "Limit: \(engine.ceiling.title)")
        }
    }

    // MARK: - Level ladder
    private var levelCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Difficulty level")
                .font(.headline)
                .foregroundStyle(Color.btPrimary)

            HStack(spacing: 8) {
                ForEach(levels, id: \.rawValue) { level in
                    Text(level.title)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundStyle(level == engine.current ? Color.btOnPrimary : Color.btTextDark)
                        .background(level == engine.current ? Color.btPrimary : Color.btMint)
                        .clipShape(Capsule())
                        .opacity(isInRange(level) ? 1 : 0.35)
                }
            }

            SkillMeter(engine: engine)

            Text("Before each question the app predicts your chance of getting it right. Beat the prediction and your skill rises; miss it and it eases off. A quick answer counts a little more, and an answer after hints counts a little less. It never goes past your limits.")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)

            Text("Your chance at \(engine.current.title) right now: \(Int((engine.chance(at: engine.current) * 100).rounded()))%")
                .font(.subheadline)
                .foregroundStyle(Color.btTextDark)
        }
        .practiceCard()
    }

    // MARK: - Skill in every subject
    private var subjectsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your skill by subject")
                .font(.headline)
                .foregroundStyle(Color.btPrimary)
            ForEach(QuizSubject.allCases) { subject in
                let skill = learning.skill(for: subject)
                let level = skill.map { AdaptiveDifficultyEngine.level(for: $0.rating, floor: engine.floor, ceiling: engine.ceiling) }
                HStack {
                    Text(subject.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btTextDark)
                    Spacer()
                    if let skill, let level {
                        Text("\(Int(skill.rating.rounded())) · \(level.title)")
                            .font(.subheadline)
                            .foregroundStyle(Color.btPrimary)
                    } else {
                        Text("Not practised yet")
                            .font(.subheadline)
                            .foregroundStyle(Color.btTextMuted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text("Each subject has its own score, saved to your account, so practice starts where you left off.")
                .font(.caption)
                .foregroundStyle(Color.btTextMuted)
        }
        .practiceCard()
    }

    private func isInRange(_ level: Difficulty) -> Bool {
        level >= engine.floor && level <= engine.ceiling
    }

    // MARK: - Performance summary
    private var performanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Performance")
                .font(.headline)
                .foregroundStyle(Color.btPrimary)

            if let last = progress.lastResult {
                Text("Last match: \(last.correct) of \(last.total) correct")
                    .foregroundStyle(Color.btTextDark)
                HStack(spacing: 6) {
                    ForEach(progress.results) { result in
                        PracticeChip(text: label(for: result))
                    }
                }
            } else {
                Text("No matches played yet.")
                    .foregroundStyle(Color.btTextMuted)
            }

            Text("Tough matches in a row: \(progress.lossStreak)")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
        }
        .practiceCard()
    }

    private func label(for result: MatchResult) -> String {
        "\(result.correct)/\(result.total)"
    }

    // MARK: - Recommendation
    @ViewBuilder
    private var recommendationCard: some View {
        if progress.shouldRecommend {
            PracticeInfoCard(
                title: "Tough streak? Try AI practice",
                text: "You found \(progress.lossStreak) matches in a row tough. Try an unranked practice match with a hint shown for every question. No ranking, no pressure."
            )
            Button("Start AI practice") { onStartPractice() }
                .buttonStyle(BPPrimaryButtonStyle())
        } else {
            PracticeInfoCard(
                title: "You're on track",
                text: "A guided practice suggestion appears after \(PracticeProgress.lossesBeforeRecommendation) tough matches in a row."
            )
        }
    }

    // MARK: - Feedback callout
    private func feedbackCallout(_ item: MissedQuestion) -> some View {
        let q = item.question
        return VStack(alignment: .leading, spacing: 8) {
            Text("Feedback on your last mistake")
                .font(.headline)
                .foregroundStyle(Color.btStreakText)
            Text(q.text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btTextDark)
            Text("You chose: \(letter(item.chosenIndex)). \(option(q, item.chosenIndex))")
                .foregroundStyle(Color.btTextDark)
            Text("Correct answer: \(letter(q.correctIndex)). \(option(q, q.correctIndex))")
                .foregroundStyle(Color.btTextDark)
            Text(q.explanation)
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
        }
        .practiceCard(Color.btStreakBG)
    }

    private func letter(_ i: Int) -> String {
        i < letters.count ? letters[i] : "?"
    }

    private func option(_ question: Question, _ i: Int) -> String {
        i < question.options.count ? question.options[i] : ""
    }
}

#Preview {
    NavigationStack {
        PracticeRecommendationView(engine: AdaptiveDifficultyEngine(),
                                   progress: PracticeProgress())
    }
}
