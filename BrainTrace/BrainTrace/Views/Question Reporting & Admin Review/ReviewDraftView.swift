//
//  ReviewDraftView.swift
//  BrainTrace
//
//  Feature 14 · Admin Review (Sayed Ali).
//  Figma 16 · Admin question review · 02 / Review one item.
//  The admin reads a reported question or a submitted quiz, can fix any
//  question, then approves or rejects it. Rejections carry a note back.
//

import SwiftUI

struct ReviewDraftView: View {
    let item: ReviewItem

    @Environment(\.dismiss) private var dismiss

    @State private var questions: [ReviewQuestion]
    @State private var note = ""
    @State private var editing: ReviewQuestion?
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var confirm: ReviewStatus?

    private let letters = ["A", "B", "C", "D", "E", "F"]

    init(item: ReviewItem) {
        self.item = item
        _questions = State(initialValue: item.questions)
    }

    private var isReport: Bool { item.kind == .report }
    private var allComplete: Bool { !questions.isEmpty && questions.allSatisfy(\.isComplete) }
    private var edited: Bool { questions != item.questions }
    /// A report can only be marked as fixed once something was changed.
    private var canApprove: Bool { allComplete && (!isReport || edited) }
    private var hasNote: Bool { !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    if isReport { reportCard }

                    ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                        questionCard(question, number: index + 1)
                    }

                    decisionSection
                }
                .btReadableWidth()
                .padding()
            }
        }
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
            BTEyebrow(text: item.kindLabel.uppercased())
            // Reports show the whole question (the stored title is shortened for the list).
            Text(item.kind == .report ? (item.questions.first?.text ?? item.title) : item.title)
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text(item.metaLine)
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
            Text("From \(item.submitterName) · \(item.createdAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    private var reportCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(item.reason?.label ?? "Reported", systemImage: "flag.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.bpRoseText)
            if !item.note.isEmpty {
                Text("“\(item.note)”")
                    .font(.footnote)
                    .foregroundStyle(Color.btInk)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.bpRose))
    }

    private func questionCard(_ question: ReviewQuestion, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Question \(number)")
                    .font(.footnote.bold())
                    .foregroundStyle(Color.btPrimary)
                Spacer()
                Button("Edit") { editing = question }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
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
                BTErrorText(message: "Fill in the question and every answer, and make sure no two answers are the same.")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
    }

    private var decisionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isReport ? "Admin note (optional)" : "Note to the author")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btInk)
            TextField(isReport ? "What did you change?" : "Required when sending it back",
                      text: $note, axis: .vertical)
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
                if isSaving { ProgressView().tint(.white) }
                else { Text(isReport ? "Mark as fixed" : "Approve quiz") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isSaving || !canApprove)
            .opacity(canApprove ? 1 : 0.5)

            Button(isReport ? "Dismiss report" : "Send back for changes") {
                confirm = .rejected
            }
            .buttonStyle(BTSecondaryButtonStyle())
            .disabled(isSaving || (!isReport && !hasNote))
            .opacity(!isReport && !hasNote ? 0.5 : 1)

            Text(isReport
                 ? (edited ? "" : "Edit the question to mark it as fixed. ") + "Dismiss if the question is fine as it is."
                    + (item.quizID == nil ? "" : " This one is from a player's quiz, so the correction goes to that quiz.")
                 : "Approved quizzes can be shared and played. Sent-back quizzes return to the author with your note.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    // MARK: Actions

    private var confirmTitle: String {
        switch confirm {
        case .approved: isReport ? "Mark this report as fixed?" : "Approve this quiz?"
        case .rejected: isReport ? "Dismiss this report?" : "Send this quiz back?"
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
                try await ReviewService.decide(item, status: status, questions: questions, note: note)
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
