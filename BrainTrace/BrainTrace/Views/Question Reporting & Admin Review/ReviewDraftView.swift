//
//  ReviewDraftView.swift
//  BrainTrace
//
//  Feature 14 · Admin Review (Sayed Ali).
//  Figma 16 · Admin question review · 02 / Review one item.
//  The admin reads a reported question or a submitted quiz, then approves or rejects it.
//  Only reported questions can be edited here (to fix them). A player's quiz stays their
//  own words: the admin approves or rejects each question, and a rejected one goes back
//  with a reason and a comment. The AI fills in those decisions first (QuizPreCheck);
//  the admin checks them, changes what they like, and decides.
//

import SwiftUI

struct ReviewDraftView: View {
    let group: ReviewGroup
    /// false once it has left the queue, because an admin decided on it.
    let isOpen: Bool

    @Environment(\.dismiss) private var dismiss

    @State private var questions: [ReviewQuestion]
    @State private var note = ""
    @State private var editing: ReviewQuestion?
    @State private var isSaving = false
    @State private var isDone = false
    /// The questions as they were when this opened, to know if the admin changed something.
    @State private var original: [ReviewQuestion]
    @State private var errorMessage: String?
    @State private var confirm: ReviewStatus?

    /// Quizzes: the decision on each question so far, by question id.
    @State private var verdicts: [UUID: QuestionVerdict]

    /// Where to scroll after a question is approved. A new value each time, so it always runs.
    @State private var scrollRequest: ScrollRequest?
    private struct ScrollRequest: Equatable {
        let id = UUID()
        let target: AnyHashable
    }
    private static let decisionID = "decision"

    /// Quizzes: the AI's first look.
    private enum PreCheck { case notStarted, running, done, failed }
    @State private var preCheck: PreCheck = .notStarted
    /// What the AI suggested, to show which decisions are still its own.
    @State private var suggested: [UUID: QuestionVerdict] = [:]

    private let letters = ["A", "B", "C", "D", "E", "F"]

    /// `verdicts` is only for previews.
    init(group: ReviewGroup, isOpen: Bool = true, verdicts: [QuestionVerdict] = [], fromAI: Bool = false) {
        self.group = group
        self.isOpen = isOpen
        let questions = group.lead.questions
        _questions = State(initialValue: questions)
        _original = State(initialValue: questions)
        let decided = Dictionary(zip(questions.map(\.id), verdicts), uniquingKeysWith: { first, _ in first })
        _verdicts = State(initialValue: decided)
        if fromAI {
            _suggested = State(initialValue: decided)
            _preCheck = State(initialValue: .done)
        }
    }

    private var item: ReviewItem { group.lead }
    private var isReport: Bool { group.isReport }
    /// Another admin decided while this one was still reading.
    private var handledByOther: Bool { !isOpen && !isSaving && !isDone }
    private var allComplete: Bool { !questions.isEmpty && questions.allSatisfy(\.isComplete) }
    private var edited: Bool { questions != original }
    /// A report can only be marked as fixed once something was changed.
    private var canApprove: Bool { allComplete && (!isReport || edited) }

    // Quizzes: every question needs a decision, then the quiz is approved or goes back as a whole.
    private var undecidedCount: Int { questions.filter { verdicts[$0.id] == nil }.count }
    private var rejectedCount: Int { verdicts.values.filter { !$0.isApproved }.count }
    private var reviewIsFinished: Bool { undecidedCount == 0 && verdicts.values.allSatisfy(\.isFinished) }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    if handledByOther { handledCard }

                    if isReport { reportCard }

                    if !isReport, !handledByOther { preCheckCard }

                    ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                        questionCard(question, number: index + 1)
                            .id(question.id)
                    }

                    if !handledByOther {
                        if isReport { decisionSection } else { quizDecisionSection.id(Self.decisionID) }
                    }
                }
                .btReadableWidth()
                .padding()
            }
            // Approved a question: go to the next one by itself.
            .onChange(of: scrollRequest) { _, request in
                guard let request else { return }
                withAnimation(.easeInOut(duration: 0.4)) { scroll.scrollTo(request.target, anchor: .top) }
            }
            }
        }
        .task { await runPreCheck() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(isReport ? "Review report" : "Review quiz").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .sheet(item: $editing) { question in
            ReviewQuestionEditor(question: question) { updated in
                if let index = questions.firstIndex(where: { $0.id == updated.id }) {
                    questions[index] = updated
                }
                editing = nil
            } onCancel: {
                editing = nil
            }
        }
        // Alerts sit in the middle of the screen (dialogs were anchored at the top).
        .alert(confirmTitle, isPresented: Binding(
            get: { confirm != nil }, set: { if !$0 { confirm = nil } }
        )) {
            if let confirm {
                Button(confirmButton(confirm), role: confirm == .rejected ? .destructive : nil) {
                    decide(confirm)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            BTEyebrow(text: isReport ? "REPORTED QUESTION" : item.kindLabel.uppercased())
            // Reports show the whole question (the stored title is shortened for the list).
            Text(item.kind == .report ? (item.questions.first?.text ?? item.title) : item.title)
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text(group.metaLine)
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
            Text("\(group.items.count > 1 ? "First reported by" : "From") \(item.submitterName) · \(item.createdAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    private var reportCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(group.reportedByText, systemImage: "flag.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.bpRoseText)
            ForEach(group.reasons, id: \.reason) { entry in
                HStack {
                    Text(entry.reason.label)
                    Spacer()
                    if group.items.count > 1 { Text("\(entry.count)").bold() }
                }
                .font(.footnote)
                .foregroundStyle(Color.btInk)
                .accessibilityElement(children: .combine)
            }
            ForEach(group.items.filter { !$0.note.isEmpty }) { report in
                Text("“\(report.note)”" + (group.items.count > 1 ? " (\(report.submitterName))" : ""))
                    .font(.footnote)
                    .foregroundStyle(Color.btInk)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.bpRose))
    }

    private var handledCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Another admin already handled this", systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btPrimary)
            Text("Your changes weren't saved.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
            Button("Back to the queue") { dismiss() }
                .buttonStyle(BTSecondaryButtonStyle())
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.btCardTint))
    }

    private func questionCard(_ question: ReviewQuestion, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Question \(number)")
                    .font(.footnote.bold())
                    .foregroundStyle(Color.btPrimary)
                Spacer()
                if isReport {
                    Button("Edit") { editing = question }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                        .disabled(handledByOther)
                }
            }
            Text(question.text)
                .font(.headline)
                .foregroundStyle(Color.btInk)
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                let correct = index == question.correctIndex
                HStack(spacing: 8) {
                    Text(letter(index)).font(.footnote.bold())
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
            if !question.explanation.isEmpty {
                Text(question.explanation)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            if !question.isComplete {
                BTErrorText(message: isReport
                            ? "Fill in the question and every answer, and make sure no two answers are the same."
                            : "Something is missing here, or two answers are the same. Reject this question.")
            }
            if !isReport, !handledByOther { verdictControls(question, number: number) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
    }

    private var decisionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Admin note (optional)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btInk)
            TextField("What did you change?", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .btTextFieldStyle()

            if edited {
                Label("You edited this. The fixed version is saved with your decision.",
                      systemImage: "pencil")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }

            if let errorMessage { BTErrorText(message: errorMessage) }

            Button {
                confirm = .approved
            } label: {
                if isSaving { ProgressView().tint(.btActionInk) }
                else { Text("Mark as fixed") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isSaving || !canApprove)
            .opacity(canApprove ? 1 : 0.5)

            Button(group.items.count > 1 ? "Dismiss all \(group.items.count) reports" : "Dismiss report") {
                confirm = .rejected
            }
            .buttonStyle(BTSecondaryButtonStyle())
            .disabled(isSaving)

            Text((edited ? "" : "Edit the question to mark it as fixed. ") + "Dismiss if the question is fine as it is."
                 + (item.quizID == nil ? "" : " This one is from a player's quiz, so the correction goes to that quiz."))
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    // MARK: Quiz: the AI's first look

    private func runPreCheck() async {
        guard !isReport, isOpen, preCheck == .notStarted else { return }
        preCheck = .running
        let result = await QuizPreCheck.check(questions, subject: item.subject)
        guard !Task.isCancelled else { preCheck = .notStarted; return }
        guard let result else { preCheck = .failed; return }
        withAnimation(.snappy) {
            // Never over a decision the admin made while it was checking.
            for (id, verdict) in result.verdicts where verdicts[id] == nil {
                verdicts[id] = verdict
                suggested[id] = verdict
            }
            preCheck = .done
        }
    }

    /// "Question 3" / "Questions 3 and 5" / nil
    private func numbers(where matches: (ReviewQuestion) -> Bool) -> String? {
        let found = questions.enumerated().filter { matches($0.element) }.map { "\($0.offset + 1)" }
        guard !found.isEmpty else { return nil }
        return (found.count == 1 ? "Question " : "Questions ") + ListFormatter.localizedString(byJoining: found)
    }

    @ViewBuilder
    private var preCheckCard: some View {
        switch preCheck {
        case .notStarted: EmptyView()
        case .running:
            HStack(spacing: 12) {
                ProgressView()
                Text("The AI is checking the questions…").font(.subheadline)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.btInk)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.btCardTint))
        case .done, .failed:
            let rejected = numbers { suggested[$0.id]?.isApproved == false }
            let unsure = numbers { suggested[$0.id] == nil && verdicts[$0.id] == nil }
            VStack(alignment: .leading, spacing: 6) {
                Label(preCheck == .failed ? "The AI couldn't check this quiz"
                      : rejected == nil && unsure == nil ? "The AI found no problems" : "The AI found something to look at",
                      systemImage: preCheck == .failed ? "wifi.exclamationmark" : "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                if preCheck == .failed {
                    Text("Approve or reject each question yourself.")
                } else {
                    if let rejected { Text("Suggests rejecting: \(rejected)") }
                    if let unsure { Text("Not sure, please decide: \(unsure)") }
                    Text("These are only suggestions and it can be wrong. Change any of them, then decide at the bottom.")
                        .foregroundStyle(Color.btMuted)
                }
            }
            .font(.footnote)
            .foregroundStyle(Color.btInk)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.btCardTint))
        }
    }

    // MARK: Quiz: approve or reject each question

    /// Approve / Reject under a question. Rejecting opens the reason and comment.
    @ViewBuilder
    private func verdictControls(_ question: ReviewQuestion, number: Int) -> some View {
        let verdict = verdicts[question.id]
        if let verdict, suggested[question.id] == verdict {
            Label("Suggested by the AI", systemImage: "sparkles")
                .font(.caption)
                .foregroundStyle(Color.btMuted)
        }
        HStack(spacing: 10) {
            verdictButton("Approve", icon: "checkmark", color: .btPrimary, isOn: verdict?.isApproved == true,
                          label: "Approve question \(number)") {
                verdicts[question.id] = QuestionVerdict(isApproved: true)
                scrollToNext(after: question)
            }
            .disabled(!question.isComplete)
            .opacity(question.isComplete ? 1 : 0.5)
            verdictButton("Reject", icon: "xmark", color: .btDanger, isOn: verdict?.isApproved == false,
                          label: "Reject question \(number)") {
                if verdict?.isApproved != false { verdicts[question.id] = QuestionVerdict(isApproved: false) }
            }
        }
        .disabled(isSaving)
        .padding(.top, 4)

        if let verdict, !verdict.isApproved {
            VStack(alignment: .leading, spacing: 8) {
                Text("Reason for rejecting")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btInk)
                Menu {
                    ForEach(ReportReason.allCases) { reason in
                        Button(reason.label) { verdicts[question.id]?.reason = reason }
                    }
                } label: {
                    QuizMenuLabel(text: verdict.reason?.label ?? "Choose a reason")
                }
                TextField(verdict.reason == .other ? "Comment (required)" : "Comment for the author (optional)",
                          text: Binding(get: { verdicts[question.id]?.comment ?? "" },
                                        set: { verdicts[question.id]?.comment = String($0.prefix(QuestionVerdict.commentLimit)) }),
                          axis: .vertical)
                    .lineLimit(2...5)
                    .btTextFieldStyle()
                Text("\(verdict.comment.count)/\(QuestionVerdict.commentLimit)")
                    .font(.caption)
                    .foregroundStyle(Color.btMuted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btDangerTint))
            .transition(.opacity)
        }
    }

    /// The next question without a decision (then any skipped above), or the final buttons.
    private func scrollToNext(after question: ReviewQuestion) {
        let index = questions.firstIndex { $0.id == question.id } ?? 0
        let next = (questions[(index + 1)...] + questions[..<index]).first { verdicts[$0.id] == nil }
        scrollRequest = ScrollRequest(target: next.map { AnyHashable($0.id) } ?? AnyHashable(Self.decisionID))
    }

    private func verdictButton(_ title: String, icon: String, color: Color, isOn: Bool, label: String,
                               action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isOn ? Color.btOnPrimary : color)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(isOn ? color : .clear))
                .overlay(Capsule().strokeBorder(color, lineWidth: isOn ? 0 : 1.5))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var quizDecisionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Note about the whole quiz (optional)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btInk)
            TextField("E.g. nice topic, just two small fixes", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .btTextFieldStyle()

            if let errorMessage { BTErrorText(message: errorMessage) }

            Button {
                confirm = rejectedCount == 0 ? .approved : .rejected
            } label: {
                if isSaving { ProgressView().tint(.btActionInk) }
                else { Text(rejectedCount == 0 ? "Approve quiz" : "Send back · \(rejectedCount) to fix") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isSaving || !reviewIsFinished)
            .opacity(reviewIsFinished ? 1 : 0.5)

            Text(undecidedCount > 0 ? "Approve or reject every question first (\(undecidedCount) left)."
                 : !reviewIsFinished ? "Choose a reason for each rejected question."
                 : rejectedCount == 0 ? "Every question is approved, so the author can play this quiz in a room."
                 : "The author sees your comment on each rejected question, fixes it and sends the quiz again.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    // MARK: Actions

    private var reportsText: String {
        group.items.count > 1 ? "all \(group.items.count) reports" : "this report"
    }

    private var confirmTitle: String {
        switch confirm {
        case .approved: isReport ? "Mark \(reportsText) as fixed?" : "Approve this quiz?"
        case .rejected: isReport ? "Dismiss \(reportsText)?" : "Send this quiz back?"
        default: ""
        }
    }

    private func confirmButton(_ status: ReviewStatus) -> String {
        switch status {
        case .approved: isReport ? "Mark as fixed" : "Approve"
        default: isReport ? "Dismiss" : "Send back"
        }
    }

    private func decide(_ status: ReviewStatus) {
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await ReviewService.decide(group, status: status, questions: questions,
                                               verdicts: isReport ? [] : questions.compactMap { verdicts[$0.id] }, note: note)
                isDone = true
                dismiss()
            } catch {
                errorMessage = ReviewError(error).localizedDescription
            }
            isSaving = false
        }
    }

    private func letter(_ i: Int) -> String { i < letters.count ? letters[i] : "?" }
}

// MARK: - Edit one question

private struct ReviewQuestionEditor: View {
    @State var question: ReviewQuestion
    let onSave: (ReviewQuestion) -> Void
    let onCancel: () -> Void

    private let letters = ["A", "B", "C", "D", "E", "F"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Question").font(.subheadline.weight(.semibold))
                    TextField("Question", text: $question.text, axis: .vertical)
                        .lineLimit(2...6)
                        .btTextFieldStyle()

                    Text("Answers · tap the circle to mark the correct one")
                        .font(.subheadline.weight(.semibold))
                    ForEach(question.options.indices, id: \.self) { index in
                        HStack(spacing: 10) {
                            Button {
                                question.correctIndex = index
                            } label: {
                                Image(systemName: question.correctIndex == index
                                      ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(question.correctIndex == index
                                                     ? Color.btPrimary : Color.btMuted)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Mark answer \(letter(index)) correct")
                            .accessibilityAddTraits(question.correctIndex == index ? .isSelected : [])
                            TextField("Answer \(letter(index))", text: $question.options[index])
                                .btTextFieldStyle()
                        }
                    }

                    Text("Explanation").font(.subheadline.weight(.semibold))
                    TextField("Why the answer is right", text: $question.explanation, axis: .vertical)
                        .lineLimit(2...6)
                        .btTextFieldStyle()
                }
                .btReadableWidth()
                .foregroundStyle(Color.btInk)
                .padding(20)
            }
            .background(Color.btBackground)
            .navigationTitle("Edit question")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(question) }
                        .disabled(!question.isComplete)
                }
            }
        }
    }

    private func letter(_ i: Int) -> String { i < letters.count ? letters[i] : "?" }
}

// MARK: - Previews (made-up reports, no Firebase)

private func previewGroup() -> ReviewGroup {
    let question = ReviewQuestion(text: "Which planet is closest to the Sun?",
                                  options: ["Venus", "Mercury", "Earth", "Mars"],
                                  correctIndex: 0, explanation: "It orbits at about 58 million km.")
    let reports: [(name: String, reason: ReportReason, note: String)] = [
        ("Maya", .wrongAnswer, "It's Mercury, not Venus."), ("Jules", .wrongAnswer, ""), ("Omar", .typo, "")
    ]
    let items = reports.compactMap { report in
        ReviewItem(id: "report-\(report.name)", data: [
            "kind": "report", "status": "open", "title": question.text, "subject": "Science", "level": 1,
            "source": report.name == "Omar" ? "Practice" : "Room BT7K2P", "questions": [question.firestoreData],
            "reason": report.reason.rawValue, "note": report.note,
            "submittedBy": report.name, "submitterName": report.name
        ])
    }
    return ReviewGroup.grouping(items)[0]
}

#Preview("Reported by 3") {
    NavigationStack { ReviewDraftView(group: previewGroup()) }
}

#Preview("Submitted quiz") {
    let question = previewGroup().lead.questions[0].firestoreData
    let quiz = ReviewItem(id: "quiz", data: ["kind": "quiz", "status": "open", "title": "Space basics", "subject": "Science",
                                             "level": 2, "source": "Quiz Creator", "questions": [question, question],
                                             "submittedBy": "maya", "submitterName": "Maya"])!
    NavigationStack {
        ReviewDraftView(group: ReviewGroup(quiz),
                        verdicts: [QuestionVerdict(isApproved: false, reason: .wrongAnswer, comment: "It's Mercury, not Venus."),
                                   QuestionVerdict(isApproved: true)])
    }
}

#Preview("Checked by the AI") {
    let question = previewGroup().lead.questions[0].firestoreData
    let quiz = ReviewItem(id: "quiz", data: ["kind": "quiz", "status": "open", "title": "Space basics", "subject": "Science",
                                             "level": 2, "source": "Quiz Creator", "questions": [question, question],
                                             "submittedBy": "maya", "submitterName": "Maya"])!
    NavigationStack {
        ReviewDraftView(group: ReviewGroup(quiz),
                        verdicts: [QuestionVerdict(isApproved: false, reason: .wrongAnswer,
                                                   comment: "Please check which answer is right, and that only one is."),
                                   QuestionVerdict(isApproved: true)], fromAI: true)
    }
}

#Preview("Handled by another admin") {
    NavigationStack { ReviewDraftView(group: previewGroup(), isOpen: false) }
}
