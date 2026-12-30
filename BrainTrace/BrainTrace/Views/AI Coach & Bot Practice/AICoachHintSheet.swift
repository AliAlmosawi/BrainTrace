import SwiftUI
import Combine
// MARK: - The sheet
struct AICoachHintSheet: View {
    let question: Question
    var timerLine: String? = nil
    var onClose: () -> Void

    @State private var nudge: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PracticeTagChip(text: "AI GUIDANCE · NO POINT PENALTY")

                Text("A nudge, not the answer")
                    .btFont(size: 26, weight: .semibold)
                    .foregroundStyle(Color.btTextDark)

                Group {
                    if let nudge {
                        Text(nudge)
                    } else {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Your coach is thinking…")
                        }
                    }
                }
                .font(.body)
                .foregroundStyle(Color.btTextDark)

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "lightbulb")
                        .foregroundStyle(Color.btPrimary)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(question.skill ?? "Separate fact from assumption")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text(question.secondHint ?? "Check what the facts guarantee, not what they suggest.")
                            .font(.footnote)
                            .foregroundStyle(Color.btTextMuted)
                    }
                }
                .practiceCard(Color.btMint.opacity(0.7), radius: 16)

                if let timerLine {
                    Text(timerLine)
                        .font(.footnote)
                        .foregroundStyle(Color.btTextMuted)
                }

                Button("Back to question", action: onClose)
                    .buttonStyle(BPPrimaryButtonStyle())

                Button("Close hint", action: onClose)
                    .font(.footnote)
                    .foregroundStyle(Color.btPrimary)
                    .frame(maxWidth: .infinity)
            }
            .btReadableWidth()
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 8)
        }
        .background(Color.btSurface)
        .task(id: question.id) {
            // Device cache, then Firestore, then Gemini, then the static hint
            nudge = await HintService.hint(for: question)
        }
    }
}

// MARK: - One place that sets the sheet's look
extension View {
    func coachHintSheet(isPresented: Binding<Bool>,
                        question: Question,
                        timerLine: String? = nil) -> some View {
        sheet(isPresented: isPresented) {
            AICoachHintSheet(question: question, timerLine: timerLine) {
                isPresented.wrappedValue = false
            }
            .presentationDetents([.fraction(0.72), .large])
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(28)
            .presentationBackground(Color.btSurface)
        }
    }
}

// MARK: - Preview of the multiplayer match screen behind the sheet
// Multiplayer (Features 3 and 4) is not built yet, so this screen only shows the design
// and uses the same sheet that the practice match uses.
struct CoachMatchPreview: View {
    var questionNumber: Int = 7
    @State private var remaining = 20
    @State private var showHint: Bool

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let letters = ["A", "B", "C", "D"]

    private let question = Question(
        text: "Every solar lab is a learning hub. Some learning hubs are rural. What must be true?",
        options: ["Some solar labs are rural.",
                  "Some learning hubs are solar labs.",
                  "No solar lab is rural."],
        correctIndex: 1,
        explanation: "Every solar lab is a learning hub, so some learning hubs are solar labs.",
        hint: "Imagine two circles inside “learning hubs”: solar labs and rural hubs. Do the facts guarantee those circles overlap?",
        difficulty: .expert,
        secondHint: "“Some” does not tell us which learning hubs are rural.",
        skill: "Separate fact from assumption")

    init(questionNumber: Int = 7, showHint: Bool = false) {
        self.questionNumber = questionNumber
        _showHint = State(initialValue: showHint)
    }

    private var clock: String { String(format: "00:%02d", remaining) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PracticeHeader(leadingSystemImage: "chevron.left", trailingTitle: "Exit")

                Text("Trust your reasoning")
                    .btFont(size: 30, weight: .semibold)
                    .foregroundStyle(Color.btTextDark)
                    .padding(.top, 12)
                Text("Question \(questionNumber) of 10 · Room BT7K2P")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)

                HStack {
                    Text("You 620")
                    Spacer()
                    Text("Maya 580")
                    Spacer()
                    Text("Jules 460")
                }
                .font(.footnote)
                .foregroundStyle(Color.btTextMuted)

                HStack {
                    PracticeTagChip(text: "LOGIC · HIGH TIER")
                    Spacer()
                    Text(clock)
                        .font(.title3.monospacedDigit())
                        .foregroundStyle(Color.btTextDark)
                }
                PracticeProgressBar(fraction: Double(questionNumber) / 10)

                Text(question.text)
                    .btFont(size: 20, weight: .medium)
                    .foregroundStyle(Color.btTextDark)
                Text("AI-generated · Reasoning about access to learning")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)

                ForEach(question.options.indices, id: \.self) { i in
                    PracticeOptionCard(letter: letters[i], text: question.options[i])
                }

                Button("Ask AI Coach for a hint") { showHint = true }
                    .buttonStyle(BPSecondaryButtonStyle())
            }
            .btReadableWidth()
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(PracticeBackground().ignoresSafeArea())
        .onReceive(ticker) { _ in
            if remaining > 0 { remaining -= 1 }
        }
        .coachHintSheet(isPresented: $showHint,
                        question: question,
                        timerLine: "The clock keeps running · \(clock) remaining")
    }
}

#Preview("Question 7") {
    CoachMatchPreview(questionNumber: 7, showHint: true)
}

#Preview("Final question") {
    CoachMatchPreview(questionNumber: 10, showHint: true)
}
