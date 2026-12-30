//
//  AIStudioView.swift
//  BrainTrace
//
//  Feature 6 · AI Question Generator (Huzaifa).
//  Pick a topic, subject, format, count and level range; Gemini writes the
//  questions, the quality filter removes weak ones, and the player sends the
//  rest to the admin review queue (Feature 14). Nothing reaches players unreviewed.
//

import SwiftUI

struct AIStudioView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var topic = ""
    @State private var subject: QuizSubject
    @State private var format: QuestionFormat = .multipleChoice
    @State private var count = 5
    @State private var level: Int

    @State private var isGenerating = false
    @State private var report: QualityReport?
    @State private var generatedTopic = ""
    @State private var errorMessage: String?
    @State private var showRemoved = false
    @State private var isSending = false
    @State private var sent = false

    private let letters = ["A", "B", "C", "D"]

    init(subject: QuizSubject = .logic) {
        _subject = State(initialValue: subject)
        // Starts at the player's starting level from setup, kept inside 1–4.
        _level = State(initialValue: min(max(PlayerStore.shared.settings.startingLevel, 1), 4))
    }

    private var topicCheck: TopicCheck { TopicCheck(topic) }

    private var suggestions: [String] {
        switch subject {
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
                 ? "Pick a topic. The AI writes the questions and an admin checks them before anyone plays."
                 : "Remove any you don't like, then send the rest to an admin.")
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
                HStack(spacing: 8) {
                    ForEach(QuizSubject.allCases) { option in
                        chip(option.rawValue, selected: subject == option) {
                            if subject != option && suggestions.contains(topic) { topic = "" }
                            subject = option
                        }
                    }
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
                        ProgressView().tint(.white)
                        Text("Writing questions…")
                    }
                } else {
                    Label("Generate questions", systemImage: "sparkles")
                }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isGenerating || !topicCheck.isValid)
            .opacity(topicCheck.isValid ? 1 : 0.5)

            Text("Each question is checked for missing answers, repeats, \"all of the above\" and hints that give the answer away.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    // MARK: Step 2 · Results

    @ViewBuilder
    private func results(_ report: QualityReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(generatedTopic.uppercased()) · \(subject.rawValue.uppercased())")
                .font(.caption).bold()
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.75))
            Text("\(report.kept.count) question\(report.kept.count == 1 ? "" : "s") ready")
                .font(.title2).bold()
                .foregroundStyle(.white)
            Text(report.removedCount == 0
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

        ForEach(Array(report.kept.enumerated()), id: \.element.id) { index, question in
            questionCard(question, number: index + 1)
        }

        if let errorMessage { BTErrorText(message: errorMessage) }

        if sent {
            VStack(alignment: .leading, spacing: 6) {
                Label("Sent for review", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(Color.btPrimary)
                Text("An admin will check these questions before anyone plays them.")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btCardTint))

            Button("Done") { dismiss() }
                .buttonStyle(BTPrimaryButtonStyle())
            Button("Make more questions") { startOver() }
                .buttonStyle(BTSecondaryButtonStyle())
        } else {
            Button {
                send(report.kept)
            } label: {
                if isSending { ProgressView().tint(.white) }
                else { Text("Send \(report.kept.count) for review") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isSending || report.kept.isEmpty)
            .opacity(report.kept.isEmpty ? 0.5 : 1)

            Button("Start over") { startOver() }
                .buttonStyle(BTSecondaryButtonStyle())
                .disabled(isSending)
        }
    }

    private func questionCard(_ question: GeneratedQuestion, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Question \(number) · \(Difficulty(rawValue: question.level)?.title ?? "Level \(question.level)")")
                    .font(.footnote.bold())
                    .foregroundStyle(Color.btPrimary)
                Spacer()
                if !sent {
                    Button(role: .destructive) {
                        remove(question)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Remove question \(number)")
                }
            }
            Text(question.text)
                .font(.headline)
                .foregroundStyle(Color.btInk)
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                let correct = index == question.correctIndex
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
            Text(question.explanation)
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
            if let hint = question.hints.first {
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
                .foregroundStyle(selected ? .white : Color.btPrimary)
                .background(Capsule().fill(selected ? Color.btPrimary : Color.btCardTint))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Actions

    private func generate() {
        isGenerating = true
        errorMessage = nil
        let request = GenerationRequest(topic: topic, subject: subject, count: count,
                                        level: level, format: format)
        Task {
            do {
                let result = try await QuestionGenerator.generate(request)
                generatedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
                sent = false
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

    private func send(_ questions: [GeneratedQuestion]) {
        isSending = true
        errorMessage = nil
        Task {
            do {
                try await ReviewService.submitGenerated(questions, topic: generatedTopic, subject: subject)
                sent = true
            } catch {
                errorMessage = ReviewError(error).localizedDescription
            }
            isSending = false
        }
    }

    private func startOver() {
        report = nil
        sent = false
        errorMessage = nil
        showRemoved = false
    }
}

#Preview {
    NavigationStack { AIStudioView() }
        .previewEnvironment()
}
