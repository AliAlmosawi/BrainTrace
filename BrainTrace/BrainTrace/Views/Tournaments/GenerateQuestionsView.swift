//
//  GenerateQuestionsView.swift
//  BrainTrace
//
//  Admin: "Generate questions" on the New tournament screen (Feature 13, using
//  Feature 6's Gemini setup). Same layout as AI Studio: pick a topic, question type,
//  difficulty and how many, then generate. Unlike AI Studio it covers every tournament
//  type (multiple choice, true or false, fill in the blank, pick all, put in order),
//  and the questions the admin keeps go straight into the tournament being made.
//

import SwiftUI

struct GenerateQuestionsView: View {
    /// e.g. "Science", or the typed topic for "Others".
    let subjectName: String
    /// The matching game subject, if it is one of the four (for topic ideas).
    let quizSubject: QuizSubject?
    /// Questions the tournament already has, so the AI doesn't repeat them.
    let existing: [String]
    /// Called with the questions the admin keeps.
    let onAdd: ([TournamentQuestion]) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var topic = ""
    @State private var kind: QuestionKind?          // nil = a mix of every type
    @State private var level: Int
    @State private var count = 5

    @State private var isGenerating = false
    @State private var readyCount = 0                // shown while batches come in
    @State private var generation: Task<Void, Never>?  // cancelled by the Stop button
    @State private var wasStopped = false
    @State private var results: [TournamentQuestion]?
    @State private var removedCount = 0
    @State private var uncheckedCount = 0
    @State private var errorMessage: String?

    init(subjectName: String, quizSubject: QuizSubject?, level: Int,
         existing: [String], onAdd: @escaping ([TournamentQuestion]) -> Void) {
        self.subjectName = subjectName
        self.quizSubject = quizSubject
        self.existing = existing
        self.onAdd = onAdd
        _level = State(initialValue: min(max(level, 1), 4))
    }

    private var topicCheck: TopicCheck { TopicCheck(topic) }

    private var suggestions: [String] {
        switch quizSubject {
        case .logic: ["Syllogisms", "If-then statements", "Number patterns", "Logical fallacies"]
        case .science: ["Photosynthesis", "Newton's laws", "The water cycle", "Cells"]
        case .history: ["Ancient Dilmun", "World War I", "The Silk Road", "The Industrial Revolution"]
        case .tech: ["Networking basics", "Swift optionals", "Databases", "Cybersecurity"]
        case nil: []
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BrainTraceBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        if let results {
                            resultsView(results)
                        } else {
                            form
                        }
                    }
                    .btReadableWidth()
                    .padding()
                }
            }
            .navigationTitle("Generate questions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                // Always visible while the AI works; questions already written are kept.
                if isGenerating {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .destructive) {
                            wasStopped = true
                            generation?.cancel()
                        } label: {
                            Label(readyCount > 0 ? "Stop · keep \(readyCount)" : "Stop", systemImage: "stop.fill")
                                .labelStyle(.titleAndIcon)
                                .foregroundStyle(Color.btDanger)
                        }
                    }
                }
            }
        }
        .tint(.btTealText)
        .onDisappear { generation?.cancel() }      // closing the sheet stops the AI too
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            BTEyebrow(text: "AI QUESTIONS · \(subjectName.uppercased())")
            Text(results == nil ? "Make questions with AI" : "Check the questions")
                .font(.largeTitle).bold()
                .foregroundStyle(Color.btInk)
            Text(results == nil
                 ? "Pick a topic and the kind of questions. The AI writes them and you choose which ones go in the tournament."
                 : "Remove any you don't like, then add the rest to the tournament.")
                .foregroundStyle(Color.btMuted)
        }
    }

    // MARK: Step 1 · Settings

    private var form: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                label("TOPIC")
                TextField(quizSubject == nil ? "e.g. \(subjectName) rules" : "e.g. \(suggestions.first ?? "Photosynthesis")",
                          text: $topic)
                    .btTextFieldStyle()
                    .submitLabel(.done)
                if !topic.isEmpty {
                    Label(topicCheck.message, systemImage: topicCheck.isValid ? "checkmark" : "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(topicCheck.isValid ? Color.btPrimary : Color.btDanger)
                }
                if !suggestions.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(suggestions, id: \.self) { suggestion in
                                chip(suggestion, selected: topic == suggestion) { topic = suggestion }
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                label("QUESTION TYPE")
                // Mix + the 5 tournament types, two per row so every name fits.
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                    typeChip(nil)
                    ForEach(QuestionKind.allCases) { typeChip($0) }
                }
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

            VStack(spacing: 12) {
                Stepper("Questions: \(count)", value: $count, in: 1...TournamentAI.maxCount)
                    .foregroundStyle(Color.btInk)
                HStack(spacing: 8) {
                    ForEach([5, 10, 25, 50, 75, 100], id: \.self) { n in
                        Button("\(n)") { count = n }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(count == n ? Color.btOnPrimary : Color.btPrimary)
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background(Capsule().fill(count == n ? Color.btPrimary : Color.btCardTint))
                            .buttonStyle(.plain)
                    }
                }
                if count > 20 {
                    Text("Large sets are written in \((count + 19) / 20) parts at the same time, so they take about as long as 20 questions.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))

            if let errorMessage { BTErrorText(message: errorMessage) }

            Button {
                generate()
            } label: {
                if isGenerating {
                    HStack(spacing: 8) {
                        ProgressView().tint(.btActionInk)
                        Text("Writing questions… \(readyCount) of \(count)")
                    }
                } else {
                    Label("Generate questions", systemImage: "sparkles")
                }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isGenerating || !topicCheck.isValid)
            .opacity(topicCheck.isValid ? 1 : 0.5)


            Text("Each question is checked for missing answers and repeats. Then the AI answers it again on its own, and it's removed if the two answers differ.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    private func typeChip(_ value: QuestionKind?) -> some View {
        let isOn = kind == value
        return Button {
            kind = value
        } label: {
            Label(value?.title ?? "Mix of all", systemImage: value?.icon ?? "shuffle")
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .foregroundStyle(isOn ? Color.btOnPrimary : Color.btPrimary)
                .background(Capsule().fill(isOn ? Color.btPrimary : Color.btCardTint))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Step 2 · Results

    @ViewBuilder
    private func resultsView(_ questions: [TournamentQuestion]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(topic.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()) · \((kind?.title ?? "Mixed types").uppercased())")
                .font(.caption).bold()
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.75))
            Text("\(questions.count) question\(questions.count == 1 ? "" : "s") ready")
                .font(.title2).bold()
                .foregroundStyle(.white)
            Text(uncheckedCount > 0
                 ? "\(uncheckedCount) of the answers couldn't be double-checked, so look them over."
                 : removedCount == 0
                 ? "Every question passed the quality check."
                 : "\(removedCount) removed by the quality check.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(LinearGradient.btHero))

        ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
            questionCard(question, number: index + 1)
        }

        if let errorMessage { BTErrorText(message: errorMessage) }

        Button("Add \(questions.count) to the tournament") {
            onAdd(questions)
            dismiss()
        }
        .buttonStyle(BTPrimaryButtonStyle())
        .disabled(questions.isEmpty)
        .opacity(questions.isEmpty ? 0.5 : 1)

        Button("Start over") {
            results = nil
            removedCount = 0
            errorMessage = nil
        }
        .buttonStyle(BTSecondaryButtonStyle())
    }

    private func questionCard(_ question: TournamentQuestion, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Question \(number) · \(question.kind.title)", systemImage: question.kind.icon)
                    .font(.footnote.bold())
                    .foregroundStyle(Color.btPrimary)
                Spacer()
                Button(role: .destructive) {
                    results?.removeAll { $0.id == question.id }
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Remove question \(number)")
            }
            Text(question.text)
                .font(.headline)
                .foregroundStyle(Color.btInk)
            answers(question)
            if !question.explanation.isEmpty {
                Text(question.explanation)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
    }

    /// The answer shown the way each type works.
    @ViewBuilder
    private func answers(_ question: TournamentQuestion) -> some View {
        switch question.kind {
        case .multipleChoice, .trueFalse, .multiSelect:
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                let correct = question.kind == .multiSelect
                    ? question.correctIndices.contains(index)
                    : index == question.correctIndex
                optionRow(tournamentOptionLetters[min(index, 5)], option, correct: correct)
            }
        case .fillBlank:
            optionRow("✓", question.answerSummary, correct: true)
        case .ordering:
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, item in
                optionRow("\(index + 1)", item, correct: true)
            }
        }
    }

    private func optionRow(_ marker: String, _ text: String, correct: Bool) -> some View {
        HStack(spacing: 8) {
            Text(marker).font(.footnote.bold())
            Text(text).font(.footnote)
            Spacer(minLength: 0)
            if correct { Image(systemName: "checkmark.circle.fill") }
        }
        .foregroundStyle(correct ? Color.btPrimary : Color.btInk)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(correct ? Color.btCardTint : Color.btBackground))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(correct ? .isSelected : [])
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

    // MARK: Generate

    private func generate() {
        isGenerating = true
        readyCount = 0
        errorMessage = nil
        let request = TournamentAI.Request(subjectName: subjectName,
                                           level: level,
                                           count: count,
                                           kind: kind,
                                           topic: topic.trimmingCharacters(in: .whitespacesAndNewlines),
                                           avoid: existing)
        wasStopped = false
        generation = Task {
            do {
                let result = try await TournamentAI.generate(request) { ready in readyCount = ready }
                removedCount = result.removed
                uncheckedCount = result.unchecked
                results = result.questions
                if result.questions.count < count && !wasStopped {
                    errorMessage = result.hitLimit
                        ? "Only \(result.questions.count) of \(count) were made: the AI's limit of requests per minute was reached. Add these, then generate again in a minute for more."
                        : "Only \(result.questions.count) of \(count) questions were ready in time. Keep these, or generate again for more."
                }
            } catch is CancellationError {
                // Stopped before any question was ready: back to the form, no error.
            } catch {
                errorMessage = error.localizedDescription
            }
            isGenerating = false
            generation = nil
        }
    }
}

#Preview {
    GenerateQuestionsView(subjectName: "Science", quizSubject: .science, level: 2, existing: []) { _ in }
}
