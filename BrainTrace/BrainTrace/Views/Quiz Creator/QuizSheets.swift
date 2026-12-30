

import SwiftUI

/// Title + short description at the top of every sheet.
private struct QuizSheetHeader: View {
    let title: String
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .btFont(size: 26, weight: .bold)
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
            .btReadableWidth()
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
                    lines: [quiz.canUseInRoom
                            ? "Open a room with this quiz and share the room code with your circle."
                            : "You can play it in a room once an admin approves it."]
                )

                BTCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(quiz.displayTitle)
                            .font(.headline)
                            .foregroundStyle(Color.btInk)
                        Text(detailLine)
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                }

                Button("Use in a room", action: onUseInRoom)
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(!quiz.canUseInRoom)
                    .opacity(quiz.canUseInRoom ? 1 : 0.5)
                Button("Close", action: onClose)
                    .buttonStyle(BTSecondaryButtonStyle())
            }
            .btReadableWidth()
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
                    lines: ["\(quiz.displayTitle) is saved as a draft on this device. Come back when inspiration strikes."]
                )

                Button("My quizzes", action: onMyQuizzes)
                    .buttonStyle(BTPrimaryButtonStyle())
                Button("Keep editing", action: onKeepEditing)
                    .buttonStyle(BTSecondaryButtonStyle())
            }
            .btReadableWidth()
            .padding(24)
        }
    }
}
