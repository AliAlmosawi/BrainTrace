//
//  ReportQuestionSheet.swift
//  BrainTrace
//
//  Feature 14 · Question Reporting (Sayed Ali).
//  Lets a player flag a question they just played. The report goes to the
//  admin review queue (reviewQueue in Firestore).
//

import SwiftUI

/// What a "Report question" button needs to know about the question.
struct ReportTarget: Identifiable {
    let id = UUID()
    let question: ReviewQuestion
    let subject: String
    let level: Int
    let source: String
    /// Set when the question is from a player's own quiz (Feature 12), so a correction reaches it.
    var quizID: String? = nil
}

struct ReportQuestionSheet: View {
    let target: ReportTarget
    let onClose: () -> Void

    @State private var reason: ReportReason?
    @State private var note = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var sent = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if sent { sentView } else { form }
                }
                .btReadableWidth()
                .padding(20)
            }
            .background(Color.btBackground)
            .navigationTitle("Report question")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(sent ? "Done" : "Cancel", action: onClose)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(target.question.text)
                .font(.headline)
                .foregroundStyle(Color.btInk)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.btSurface))

            Text("What's wrong with it?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btInk)

            VStack(spacing: 8) {
                ForEach(ReportReason.allCases) { option in
                    Button { reason = option } label: {
                        HStack {
                            Text(option.label)
                                .foregroundStyle(Color.btInk)
                            Spacer()
                            Image(systemName: reason == option ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(reason == option ? Color.btPrimary : Color.btMuted)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12)
                            .fill(reason == option ? Color.btCardTint : Color.btSurface))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(reason == option ? .isSelected : [])
                }
            }

            Text("Anything else? (optional)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btInk)
            TextField("E.g. option C is also correct", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .btTextFieldStyle()

            if let errorMessage { BTErrorText(message: errorMessage) }

            Button {
                send()
            } label: {
                if isSending { ProgressView().tint(.btActionInk) } else { Text("Send report") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(reason == nil || isSending)
            .opacity(reason == nil ? 0.5 : 1)

            Text("An admin checks every report and corrects questions that are wrong. You won't get a reply.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    private var sentView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.largeTitle)
                .foregroundStyle(Color.btPrimary)
            Text("Thanks, report sent")
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text("An admin will check it and correct it if it's wrong. You can keep playing.")
                .foregroundStyle(Color.btMuted)
            Button("Back to the game", action: onClose)
                .buttonStyle(BTPrimaryButtonStyle())
                .padding(.top, 8)
        }
    }

    private func send() {
        guard let reason else { return }
        isSending = true
        errorMessage = nil
        Task {
            do {
                try await ReviewService.report(target.question, subject: target.subject,
                                               level: target.level, source: target.source,
                                               reason: reason, note: note, quizID: target.quizID)
                sent = true
            } catch {
                errorMessage = ReviewError(error).localizedDescription
            }
            isSending = false
        }
    }
}

/// Small "Report question" link used under feedback and review screens.
struct ReportQuestionButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Report question", systemImage: "flag")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.btMuted)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ReportQuestionSheet(
        target: ReportTarget(
            question: ReviewQuestion(text: "What comes next: 3, 6, 12, 24, ...?",
                                     options: ["36", "48", "54", "72"],
                                     correctIndex: 1, explanation: "Double each number."),
            subject: "Logic", level: 2, source: "Practice"),
        onClose: {})
}
