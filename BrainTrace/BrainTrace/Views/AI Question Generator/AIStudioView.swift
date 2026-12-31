//
//  AIStudioView.swift
//  BrainTrace
//
//  Feature 6 · AI Question Generator (Huzaifa).
//  Pick a topic, subject, format, count and level range; Gemini writes the
//  questions, the quality filter removes weak ones, and the host plays the rest in
//  their own room straight away. They stay in that room: they aren't added to the
//  game's public questions, so no admin has to approve them, and the room is unranked.
//

import SwiftUI

struct AIStudioView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var topic = ""
    @State private var subject: QuizSubject
    /// "Others": any topic outside the game's four subjects.
    @State private var isOthers: Bool
    @State private var format: QuestionFormat = .multipleChoice
    @State private var count = 5
    @State private var level: Int

    @State private var isGenerating = false
    @State private var report: QualityReport?
    @State private var generatedTopic = ""
    @State private var errorMessage: String?
    @State private var showRemoved = false
    /// Off at first, so the host can play the questions without having seen the answers.
    @State private var showAnswers = false

    private let letters = ["A", "B", "C", "D"]

    /// The host chose to play these questions in the room they're setting up.
    var onUse: (QuizDraft) -> Void

    init(subject: QuizSubject = .logic, others: Bool = false, onUse: @escaping (QuizDraft) -> Void = { _ in }) {
        self.onUse = onUse
        _subject = State(initialValue: subject)
        _isOthers = State(initialValue: others)
        // Starts at the player's starting level from setup, kept inside 1–4.
        _level = State(initialValue: min(max(PlayerStore.shared.settings.startingLevel, 1), 4))
    }

    private var topicCheck: TopicCheck { TopicCheck(topic) }

    private var subjectName: String { isOthers ? "Others" : subject.rawValue }

    private var suggestions: [String] {
        if isOthers { return ["Football", "Geography", "Music", "Healthy eating"] }
        return switch subject {
        case .logic: ["Syllogisms", "If-then statements", "Number patterns", "Logical fallacies"]
        case .science: ["Photosynthesis", "Newton's laws", "The water cycle", "Cells"]
        case .history: ["Ancient Dilmun", "World War I", "The Silk Road", "The Industrial Revolution"]
        case .tech: ["Networking basics", "Swift optionals", "Databases", "Cybersecurity"]
        }
    }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    if let report {
                        results(report)
                    } else {
                        form
                            .disabled(isGenerating)     // the questions belong to these choices
                    }
                }
                .btReadableWidth()
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("AI Studio").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            BTEyebrow(text: "AI QUESTION GENERATOR")
            Text(report == nil ? "Make questions with AI" : "Check the questions")
                .font(.largeTitle).bold()
                .foregroundStyle(Color.btInk)
            Text(report == nil
                 ? "Pick a topic. The AI writes the questions and you can play them in your room straight away."
                 : "Remove any you don't like, then play the rest in your room.")
                .foregroundStyle(Color.btMuted)
        }
    }

    // MARK: Step 1 · Settings

    private var form: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                label("TOPIC")
                TextField("e.g. Photosynthesis", text: $topic)
                    .btTextFieldStyle()
                    .submitLabel(.done)
                if !topic.isEmpty {
                    Label(topicCheck.message, systemImage: topicCheck.isValid ? "checkmark" : "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(topicCheck.isValid ? Color.btPrimary : Color.btDanger)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions, id: \.self) { suggestion in
                            chip(suggestion, selected: topic == suggestion) { topic = suggestion }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                label("SUBJECT")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(QuizSubject.allCases) { option in
                            chip(option.rawValue, selected: !isOthers && subject == option) {
                                if (isOthers || subject != option) && suggestions.contains(topic) { topic = "" }
                                isOthers = false
                                subject = option
                            }
                        }
                        chip("Others", selected: isOthers) {
                            if !isOthers && suggestions.contains(topic) { topic = "" }
                            isOthers = true
                        }
                    }
                }
                if isOthers {
                    Text("Any topic outside the four subjects. Type it in the box above.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                label("FORMAT")
                Picker("Format", selection: $format) {
                    ForEach(QuestionFormat.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 8) {
                label("DIFFICULTY")
                Picker("Difficulty", selection: $level) {
                    ForEach(1...4, id: \.self) { value in
                        Text(Difficulty(rawValue: value)?.title ?? "\(value)").tag(value)
                    }
                }
                .pickerStyle(.segmented)
            }

            Stepper("Questions: \(count)", value: $count, in: 3...10)
                .foregroundStyle(Color.btInk)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))

            if let errorMessage { BTErrorText(message: errorMessage) }

            Button {
                generate()
            } label: {
                if isGenerating {
                    HStack(spacing: 8) {
                        ProgressView().tint(.btActionInk)
                        Text("Writing questions…")
                    }
                } else {
                    Label("Generate questions", systemImage: "sparkles")
                }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isGenerating || !topicCheck.isValid)
            .opacity(topicCheck.isValid ? 1 : 0.5)

            Text("Each question is checked for missing answers, repeats and hints that give the answer away. Then the AI answers it again on its own, and it's removed if the two answers differ.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    // MARK: Step 2 · Results

    @ViewBuilder
    private func results(_ report: QualityReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(generatedTopic.uppercased()) · \(subjectName.uppercased())")
                .font(.caption).bold()
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.75))
            Text("\(report.kept.count) question\(report.kept.count == 1 ? "" : "s") ready")
                .font(.title2).bold()
                .foregroundStyle(.white)
            Text(!report.answersChecked ? "The answers couldn't be double-checked this time, so look them over."
                 : report.removedCount == 0
                 ? "Every question passed the quality check."
                 : "\(report.removedCount) removed by the quality check.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(LinearGradient.btHero))

        if report.removedCount > 0 {
            DisclosureGroup("Why some were removed", isExpanded: $showRemoved) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(report.removedReasons, id: \.self) { reason in
                        Text("• " + reason).font(.footnote)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.btInk)
            .tint(Color.btPrimary)
        }

        Toggle(isOn: $showAnswers) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Show answers").bold()
                    .foregroundStyle(Color.btInk)
                Text("Leave this off if you're playing too. AI can make mistakes, so turn it on to check them.")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
        }
        .tint(Color.btPrimary)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))

        ForEach(Array(report.kept.enumerated()), id: \.element.id) { index, question in
            questionCard(question, number: index + 1)
        }

        if let errorMessage { BTErrorText(message: errorMessage) }

        let enough = report.kept.count >= QuizDraft.minimumQuestions
        Button("Use \(report.kept.count) in this room") {
            onUse(roomQuiz(report.kept))
            dismiss()
        }
        .buttonStyle(BTPrimaryButtonStyle())
        .disabled(!enough)
        .opacity(enough ? 1 : 0.5)
        Text(enough ? "Only your room gets these questions, and it's unranked."
                    : "A room needs at least \(QuizDraft.minimumQuestions) questions.")
            .font(.footnote)
            .foregroundStyle(Color.btMuted)

        Button("Start over") { startOver() }
            .buttonStyle(BTSecondaryButtonStyle())
    }

    /// The questions as a quiz the room can play. It isn't saved in My quizzes.
    private func roomQuiz(_ questions: [GeneratedQuestion]) -> QuizDraft {
        var quiz = QuizDraft()
        quiz.title = "AI: " + generatedTopic
        quiz.subject = isOthers ? generatedTopic : subject.rawValue
        quiz.level = questions.first?.level ?? level
        quiz.questions = questions.map {
            QuizQuestionDraft(text: $0.text, options: $0.options, correctIndex: $0.correctIndex,
                              explanation: $0.explanation)
        }
        return quiz
    }

    private func questionCard(_ question: GeneratedQuestion, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Question \(number) · \(Difficulty.title(for: question.level))")
                    .font(.footnote.bold())
                    .foregroundStyle(Color.btPrimary)
                Spacer()
                Button(role: .destructive) {
                    remove(question)
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Remove question \(number)")
            }
            Text(question.text)
                .font(.headline)
                .foregroundStyle(Color.btInk)
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                let correct = showAnswers && index == question.correctIndex
                HStack(spacing: 8) {
                    Text(index < letters.count ? letters[index] : "?").font(.footnote.bold())
                    Text(option).font(.footnote)
                    Spacer(minLength: 0)
                    if correct { Image(systemName: "checkmark.circle.fill") }
                }
                .foregroundStyle(correct ? Color.btPrimary : Color.btInk)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10)
                    .fill(correct ? Color.btCardTint : Color.btBackground))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(correct ? .isSelected : [])
            }
            if showAnswers {
                Text(question.explanation)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            if showAnswers, let hint = question.hints.first {
                Label(hint, systemImage: "lightbulb")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
    }

    // MARK: Small pieces

    private func label(_ text: String) -> some View {
        Text(text).font(.caption).bold()
            .tracking(1.0)
            .foregroundStyle(Color.btMuted)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(selected ? Color.btOnPrimary : Color.btPrimary)
                .background(Capsule().fill(selected ? Color.btPrimary : Color.btCardTint))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Actions

    private func generate() {
        isGenerating = true
        errorMessage = nil
        let request = GenerationRequest(topic: topic, subjectName: isOthers ? "General knowledge" : subject.rawValue, count: count,
                                        level: level, format: format)
        Task {
            do {
                let result = try await QuestionGenerator.generate(request)
                generatedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
                showAnswers = false
                report = result
            } catch {
                errorMessage = error.localizedDescription
            }
            isGenerating = false
        }
    }

    private func remove(_ question: GeneratedQuestion) {
        report?.kept.removeAll { $0.id == question.id }
    }

    private func startOver() {
        report = nil
        showAnswers = false
        errorMessage = nil
        showRemoved = false
    }
}

#Preview {
    NavigationStack { AIStudioView() }
        .previewEnvironment()
}

#Preview("Others") {
    NavigationStack { AIStudioView(others: true) }
        .previewEnvironment()
}
