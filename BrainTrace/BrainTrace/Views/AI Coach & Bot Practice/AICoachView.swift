import SwiftUI

struct AICoachView: View {
    @ObservedObject var engine: AdaptiveDifficultyEngine
    @ObservedObject var progress: PracticeProgress
    var onStartGuided: () -> Void
    var onShowLevel: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var showReview = false

    private var plan: CoachPlan { CoachPlanner.plan(from: progress.missed) }

    /// Missed questions saved for guided practice, across all subjects.
    private var waitingCount: Int {
        LearningStore.shared.profile.memory.values.filter { $0.dueRound != nil }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PracticeHeader(trailingTitle: "Close",
                               trailingAction: { dismiss() })

                VStack(alignment: .leading, spacing: 6) {
                    PracticeTag(text: "AI COACH")
                    Text("Find your next step.")
                        .btFont(size: 32, weight: .semibold)
                        .foregroundStyle(Color.btTextDark)
                }
                .padding(.top, 12)

                focusCard
                ruleCard
                focusedPracticeCard

                Button("See your progress") { onShowLevel() }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .btReadableWidth()
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(PracticeBackground().ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { actionButtons }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showReview) {
            CoachReviewView(missed: progress.missed)
        }
    }

    // MARK: - Cards
    private var focusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("YOUR FOCUS")
                .btFont(size: 10, weight: .semibold)
                .tracking(0.8)
                .foregroundStyle(Color.white.opacity(0.7))
            Text(plan.focusTitle)
                .btFont(size: 28, weight: .semibold)
                .foregroundStyle(Color.white)
            Text(plan.revisitText)
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.85))
        }
        .btHeroCard(radius: 20)
    }

    private var ruleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(plan.ruleTitle)
                .btFont(size: 20, weight: .medium)
                .foregroundStyle(Color.btTextDark)
            Text(plan.ruleText)
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
        }
        .practiceCard(Color.btSurface, radius: 18)
    }

    private var focusedPracticeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("A small, focused practice")
                .btFont(size: 20, weight: .medium)
                .foregroundStyle(Color.btTextDark)
            Text("\(plan.guidedCount) questions · \(engine.current.title) · hints on")
                .font(.subheadline)
                .foregroundStyle(Color.btPrimary)
            Text(waitingCount == 0
                 ? "Nothing saved yet. Questions you miss will wait for you here."
                 : (waitingCount == 1 ? "1 missed question is waiting for you."
                                      : "\(waitingCount) missed questions are waiting for you."))
                .font(.footnote)
                .foregroundStyle(Color.btTextMuted)
        }
        .practiceCard(Color.btMint.opacity(0.7), radius: 18)
    }

    // MARK: - Buttons (pinned at the bottom, like the design)
    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button("Start guided practice") { onStartGuided() }
                .buttonStyle(BPPrimaryButtonStyle())
            if let title = plan.reviewTitle {
                Button(title) { showReview = true }
                    .buttonStyle(BPSecondaryButtonStyle())
            }
        }
        .btReadableWidth()
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.btBackground.opacity(0.96))
    }
}

// MARK: - Review of the missed questions
struct CoachReviewView: View {
    let missed: [MissedQuestion]

    @Environment(\.dismiss) private var dismiss
    private let letters = ["A", "B", "C", "D"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if missed.isEmpty {
                        Text("Nothing to review yet. Play a practice match first.")
                            .foregroundStyle(Color.btTextMuted)
                            .padding(.top, 40)
                    }
                    ForEach(missed) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Question \(item.number)")
                                .font(.headline)
                                .foregroundStyle(Color.btPrimary)
                            Text(item.question.text)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.btTextDark)
                            Text("You chose \(letter(item.chosenIndex)). \(option(item.question, item.chosenIndex))")
                                .font(.footnote)
                                .foregroundStyle(Color.btTextDark)
                            Text("Correct answer \(letter(item.question.correctIndex)). \(option(item.question, item.question.correctIndex))")
                                .font(.footnote)
                                .foregroundStyle(Color.btTextDark)
                            Text(item.question.explanation)
                                .font(.footnote)
                                .foregroundStyle(Color.btTextMuted)
                        }
                        .practiceCard(Color.btSurface, radius: 16)
                    }
                }
                .btReadableWidth()
                .padding(20)
            }
            .background(PracticeBackground().ignoresSafeArea())
            .navigationTitle("Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func letter(_ i: Int) -> String { i < letters.count ? letters[i] : "?" }
    private func option(_ q: Question, _ i: Int) -> String { i < q.options.count ? q.options[i] : "" }
}

#Preview {
    NavigationStack {
        AICoachView(engine: AdaptiveDifficultyEngine(),
                    progress: PracticeProgress(),
                    onStartGuided: {})
    }
}
