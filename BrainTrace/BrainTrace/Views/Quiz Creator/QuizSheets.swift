

import SwiftUI

/// Title + short description at the top of every sheet.
private struct QuizSheetHeader: View {
    let title: String
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.btInk)
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(.subheadline)
                    .foregroundStyle(Color.btMuted)
            }
        }
    }
}

// MARK: - 19.5 Send for review?

struct QuizSubmitSheet: View {
    let quiz: QuizDraft
    let onSubmit: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                QuizSheetHeader(
                    title: "Send for review?",
                    lines: [
                        "\(quiz.displayTitle) · \(quiz.questionCountText)",
                        "\(quiz.subject) · Level \(quiz.level) · \(quiz.secondsPerQuestion) seconds each"
                    ]
                )

                BTCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("A quick quality check")
                            .font(.headline)
                            .foregroundStyle(Color.btInk)
                        Text("An admin checks accuracy, clarity, and explanations before public use.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                }

                Button("Submit quiz", action: onSubmit)
                    .buttonStyle(BTPrimaryButtonStyle())
                Button("Cancel", action: onCancel)
                    .buttonStyle(BTSecondaryButtonStyle())
            }
            .padding(24)
        }
    }
}

// MARK: - 19.7 / 19.9 Pass the curiosity on

struct QuizShareSheet: View {
    let quiz: QuizDraft
    let onUseInRoom: () -> Void
    let onClose: () -> Void

    private var detailLine: String {
        var parts = [quiz.status.label]
        if quiz.status == .pending { parts.append("Private demo") }
        parts.append(quiz.questionCountText)
        parts.append(quiz.subject)
        parts.append("Level \(quiz.level)")
        return parts.joined(separator: " · ")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                QuizSheetHeader(
                    title: "Pass the curiosity on.",
                    lines: ["Quiz sharing preview · No message is sent."]
                )

                BTCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(quiz.displayTitle)
                            .font(.headline)
                            .foregroundStyle(Color.btInk)
                        Text(detailLine)
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                        Text(quiz.shareLink)
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                }

                Button("Use in a room", action: onUseInRoom)
                    .buttonStyle(BTPrimaryButtonStyle())
                Button("Close", action: onClose)
                    .buttonStyle(BTSecondaryButtonStyle())
            }
            .padding(24)
        }
    }
}

// MARK: - 19.8 Draft saved

struct QuizDraftSavedSheet: View {
    let quiz: QuizDraft
    let onMyQuizzes: () -> Void
    let onKeepEditing: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                QuizSheetHeader(
                    title: "Draft saved.",
                    lines: ["\(quiz.displayTitle) is saved as a draft in this demo. Come back when inspiration strikes."]
                )

                Button("My quizzes", action: onMyQuizzes)
                    .buttonStyle(BTPrimaryButtonStyle())
                Button("Keep editing", action: onKeepEditing)
                    .buttonStyle(BTSecondaryButtonStyle())
            }
            .padding(24)
        }
    }
}
