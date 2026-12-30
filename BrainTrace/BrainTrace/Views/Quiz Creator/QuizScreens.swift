

import SwiftUI

// MARK: - Shared pieces

/// Eyebrow + big headline + one line of context.
struct QuizHeadline: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BTEyebrow(text: eyebrow)
            Text(title)
                .btFont(size: 30, weight: .bold)
                .foregroundStyle(Color.btInk)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Color.btMuted)
        }
        .padding(.bottom, 4)
    }
}

/// Small label above a field ("Quiz title").
struct QuizFieldLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Color.btInk)
    }
}

/// A field-looking row that opens a menu (level, time per question).
struct QuizMenuLabel: View {
    let text: String

    var body: some View {
        HStack {
            Text(text).foregroundStyle(Color.btInk)
            Spacer()
            Image(systemName: "chevron.up.chevron.down")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
        .btTextFieldStyle()
    }
}

enum QuizFormat {
    /// "today" for today, otherwise a short date.
    static func day(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "today" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    /// "14:30"
    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - 19.1 My quizzes

struct MyQuizzesScreen: View {
    let quizzes: [QuizDraft]
    /// Shown when sending a quiz for review failed.
    var message: String? = nil
    let onNew: () -> Void
    let onOpen: (QuizDraft) -> Void
    var onDelete: (QuizDraft) -> Void = { _ in }

    @State private var deleting: QuizDraft?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            QuizHeadline(eyebrow: "YOUR QUESTION STUDIO",
                         title: "Make curiosity yours.",
                         subtitle: "Create, refine, and share a quiz with your circle.")

            if let message {
                Label(message + " Your quiz is back in Drafts, so you can send it again.",
                      systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Color.btDanger)
            }

            Button("Create a new quiz", action: onNew)
                .buttonStyle(BTPrimaryButtonStyle())

            ForEach(quizzes) { quiz in
                QuizSummaryCard(quiz: quiz) { onOpen(quiz) }
                    .contextMenu {
                        Button("Delete quiz", systemImage: "trash", role: .destructive) { deleting = quiz }
                    }
            }

            if !quizzes.isEmpty {
                Text("Touch and hold a quiz to delete it.")
                    .font(.caption)
                    .foregroundStyle(Color.btMuted)
            }
        }
        .alert("Delete this quiz?", isPresented: Binding(get: { deleting != nil },
                                                         set: { if !$0 { deleting = nil } })) {
            Button("Delete", role: .destructive) {
                if let deleting { onDelete(deleting) }
                deleting = nil
            }
            Button("Keep it", role: .cancel) { deleting = nil }
        } message: {
            Text("“\(deleting?.displayTitle ?? "")” will be removed from all your devices.")
        }
    }
}

struct QuizSummaryCard: View {
    let quiz: QuizDraft
    let action: () -> Void

    private var statusLine: String {
        switch quiz.status {
        case .draft: return "Edited \(QuizFormat.day(quiz.updatedAt)) · Continue editing"
        case .pending: return "Submitted \(QuizFormat.day(quiz.submittedAt ?? quiz.updatedAt)) · Awaiting review"
        case .approved: return "Reviewed · Ready to share"
        case .rejected:
            let note = quiz.reviewNote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return "Sent back by an admin · " + (note.isEmpty ? "Edit and send again" : "“\(note)”")
        }
    }

    private var isPending: Bool { quiz.status == .pending }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(quiz.status.label) · \(quiz.displayTitle)")
                        .font(.headline)
                        .foregroundStyle(Color.btInk)
                    Text(quiz.summaryLine)
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                    Text(statusLine)
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }

                Text("Open \(quiz.status.label) · \(quiz.displayTitle)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isPending ? Color.btSurface : Color.clear)
                    )
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isPending ? Color.btCardTint : Color.btSurface)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 19.2 Setup

struct QuizSetupScreen: View {
    @Binding var quiz: QuizDraft
    let onContinue: () -> Void

    private let timeOptions = [15, 30, 45, 60]

    private var canContinue: Bool {
        quiz.isNamed && !quiz.subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            QuizHeadline(eyebrow: "QUIZ CREATOR · 1 OF 3",
                         title: "Start with a spark.",
                         subtitle: "Name your quiz and set the pace.")

            VStack(alignment: .leading, spacing: 8) {
                QuizFieldLabel("Quiz title")
                TextField("Everyday reasoning", text: $quiz.title)
                    .btTextFieldStyle()
            }

            VStack(alignment: .leading, spacing: 8) {
                QuizFieldLabel("Subject")
                // One of the game's subjects, so the quiz can be reviewed and played in rooms.
                Menu {
                    ForEach(QuizSubject.allCases) { option in
                        Button(option.rawValue) { quiz.subject = option.rawValue }
                    }
                } label: {
                    QuizMenuLabel(text: quiz.subject.isEmpty ? "Choose a subject" : quiz.subject)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                QuizFieldLabel("Difficulty")
                Menu {
                    ForEach(1...4, id: \.self) { level in
                        Button(Difficulty(rawValue: level)?.title ?? "Medium") { quiz.level = level }
                    }
                } label: {
                    QuizMenuLabel(text: quiz.levelName)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                QuizFieldLabel("Time per question")
                Menu {
                    ForEach(timeOptions, id: \.self) { seconds in
                        Button("\(seconds) seconds") { quiz.secondsPerQuestion = seconds }
                    }
                } label: {
                    QuizMenuLabel(text: "\(quiz.secondsPerQuestion) seconds")
                }
            }

            BTCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("A good quiz starts small.")
                        .font(.headline)
                        .foregroundStyle(Color.btInk)
                    Text("Add clear questions and an explanation for each answer.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
            }

            Button("Add questions", action: onContinue)
                .buttonStyle(BTPrimaryButtonStyle())
                .disabled(!canContinue)
                .opacity(canContinue ? 1 : 0.5)
        }
    }
}

// MARK: - 19.3 / 19.10 / 19.11 Question editor

struct QuizEditorScreen: View {
    @State private var draft: QuizQuestionDraft
    let number: Int
    let total: Int
    let onSave: (QuizQuestionDraft) -> Void
    let onCancel: () -> Void

    private let letters = ["A", "B", "C", "D"]

    /// Keeps questions and answers short enough to read quickly while playing.
    private static let questionLimit = 140
    private static let optionLimit = 50
    private static let explanationLimit = 200

    @State private var showPreview = false

    init(question: QuizQuestionDraft, number: Int, total: Int,
         onSave: @escaping (QuizQuestionDraft) -> Void,
         onCancel: @escaping () -> Void) {
        _draft = State(initialValue: question)
        self.number = number
        self.total = total
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            QuizHeadline(eyebrow: "QUIZ CREATOR · 2 OF 3",
                         title: "One good question.",
                         subtitle: "Question \(number) of \(total) · Multiple choice")

            VStack(alignment: .leading, spacing: 8) {
                QuizFieldLabel("Question")
                TextField("Write your question", text: $draft.text, axis: .vertical)
                    .lineLimit(1...4)
                    .btTextFieldStyle()
                    .onChange(of: draft.text) {
                        if draft.text.count > Self.questionLimit {
                            draft.text = String(draft.text.prefix(Self.questionLimit))
                        }
                    }
                Text("\(draft.text.count)/\(Self.questionLimit)")
                    .font(.caption)
                    .foregroundStyle(draft.text.count >= Self.questionLimit ? Color.btPrimary : Color.btMuted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            BTRowGroup {
                BTEyebrow(text: "ANSWER OPTIONS")
                ForEach(0..<4, id: \.self) { index in
                    optionRow(index)
                }
            }
            Text(draft.options.indices.contains(draft.correctIndex)
                 ? "Up to \(Self.optionLimit) characters per answer."
                 : "Tap the circle next to the right answer to mark it as correct.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)

            VStack(alignment: .leading, spacing: 8) {
                QuizFieldLabel("Explanation")
                TextField("Why is this the right answer?", text: $draft.explanation, axis: .vertical)
                    .lineLimit(1...4)
                    .btTextFieldStyle()
                    .onChange(of: draft.explanation) {
                        if draft.explanation.count > Self.explanationLimit {
                            draft.explanation = String(draft.explanation.prefix(Self.explanationLimit))
                        }
                    }
                Text("\(draft.explanation.count)/\(Self.explanationLimit)")
                    .font(.caption)
                    .foregroundStyle(draft.explanation.count >= Self.explanationLimit ? Color.btPrimary : Color.btMuted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            if let missing = draft.missingSummary {
                Text(missing)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }

            Button("Save question") { onSave(draft) }
                .buttonStyle(BTPrimaryButtonStyle())
                .disabled(!draft.isComplete)
                .opacity(draft.isComplete ? 1 : 0.5)

            Button("Preview as a player") { showPreview = true }
                .buttonStyle(BTSecondaryButtonStyle())
                .disabled(!draft.hasQuestionText)
                .opacity(draft.hasQuestionText ? 1 : 0.5)

            Button("Cancel", action: onCancel)
                .buttonStyle(BTSecondaryButtonStyle())
        }
        .sheet(isPresented: $showPreview) { previewSheet }
    }

    /// How the question will look to a player (the correct answer is marked for the author).
    private var previewSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(draft.text)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.btInk)
                    ForEach(0..<4, id: \.self) { index in
                        let isCorrect = draft.correctIndex == index
                        HStack(spacing: 12) {
                            Text(letters[index])
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Color.btMuted)
                                .frame(width: 24)
                            Text(draft.options[index].isEmpty ? "—" : draft.options[index])
                                .font(.subheadline)
                                .foregroundStyle(Color.btInk)
                            Spacer(minLength: 0)
                            if isCorrect {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.btPrimary)
                            }
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.btSurface)
                        )
                    }
                    if draft.hasExplanation {
                        Text(draft.explanation)
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                }
                .padding(20)
            }
            .navigationTitle("Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showPreview = false }
                }
            }
        }
    }

    private func optionRow(_ index: Int) -> some View {
        HStack(spacing: 10) {
            Text(letters[index])
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btMuted)
                .frame(width: 16)

            TextField("Answer \(letters[index])", text: $draft.options[index])
                .onChange(of: draft.options[index]) {
                    if draft.options[index].count > Self.optionLimit {
                        draft.options[index] = String(draft.options[index].prefix(Self.optionLimit))
                    }
                }

            Button { draft.correctIndex = index } label: {
                if draft.correctIndex == index {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                        Text("Correct answer")
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                    .fixedSize()
                } else {
                    Image(systemName: "circle")
                        .foregroundStyle(Color.btMuted.opacity(0.6))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(draft.correctIndex == index ? "Correct answer" : "Mark answer \(letters[index]) as correct")
        }
    }
}

// MARK: - 19.4 Question list

struct QuizListScreen: View {
    let quiz: QuizDraft
    let onOpenQuestion: (Int) -> Void
    let onAddQuestion: () -> Void
    let onSend: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            QuizHeadline(eyebrow: "QUIZ CREATOR · 3 OF 3",
                         title: "Ready for a second look?",
                         subtitle: "\(quiz.displayTitle) · \(quiz.subject) · \(quiz.levelName) · \(quiz.secondsPerQuestion)s")

            ForEach(Array(quiz.questions.enumerated()), id: \.element.id) { index, question in
                questionCard(question, index: index)
            }

            Button("Add a question", action: onAddQuestion)
                .buttonStyle(BTSecondaryButtonStyle())

            if !quiz.hasEnoughQuestions {
                Text("Finish at least \(QuizDraft.minimumQuestions) questions to send it for review (\(quiz.completeQuestionCount) done). Rooms need \(QuizDraft.minimumQuestions) or more.")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }

            Button("Send for review", action: onSend)
                .buttonStyle(BTPrimaryButtonStyle())
                .disabled(!quiz.hasEnoughQuestions)
                .opacity(quiz.hasEnoughQuestions ? 1 : 0.5)
        }
    }

    private func questionCard(_ question: QuizQuestionDraft, index: Int) -> some View {
        let name = String(format: "%02d", index + 1) + " · " + (question.title.isEmpty ? "Question \(index + 1)" : question.title)
        return Button { onOpenQuestion(index) } label: {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.headline)
                        .foregroundStyle(Color.btInk)
                    Text(question.text)
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                        .lineLimit(2)
                    Text("Correct: \(question.correctAnswer) · Explanation added")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                        .lineLimit(1)
                }
                Text("Open \(name)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.btSurface)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 19.6 Pending

struct QuizPendingScreen: View {
    let quiz: QuizDraft
    let onShare: () -> Void
    let onMyQuizzes: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            QuizHeadline(eyebrow: "QUIZ CREATOR · SUBMITTED",
                         title: "Your ideas are in line.",
                         subtitle: "Thanks for sharing your quiz.")

            VStack(alignment: .leading, spacing: 6) {
                Text("Pending review")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(quiz.displayTitle)
                Text("\(quiz.questionCountText) · \(quiz.subject) · \(quiz.levelName)")
                Text("Submitted \(QuizFormat.day(quiz.submittedAt ?? Date())) at \(QuizFormat.time(quiz.submittedAt ?? Date()))")
            }
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.9))
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient.btHero)
            )

            Text("An admin checks every question first. Once it's approved you can play it in a room with your circle.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)

            Button("Share", action: onShare)
                .buttonStyle(BTPrimaryButtonStyle())

            Button("My quizzes", action: onMyQuizzes)
                .buttonStyle(BTSecondaryButtonStyle())
        }
    }
}
