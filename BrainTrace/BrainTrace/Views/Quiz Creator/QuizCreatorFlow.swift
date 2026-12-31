
import SwiftUI

struct QuizCreatorFlow: View {
    enum Stage: Hashable {
        case myQuizzes, setup, editor(Int?), list, pending
    }

    enum ActiveSheet: Identifiable {
        case submit, share(UUID), draftSaved

        var id: String {
            switch self {
            case .submit: return "submit"
            case .share(let id): return "share-\(id.uuidString)"
            case .draftSaved: return "draftSaved"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss

    @State private var store = QuizStore.shared
    @State private var stage: Stage = .myQuizzes
    @State private var history: [Stage] = []
    @State private var working = QuizDraft()        // the quiz being edited
    @State private var sheet: ActiveSheet?
    @State private var roomQuiz: QuizDraft?        // "Use in a room" opens Create room with it

    var body: some View {
        VStack(spacing: 0) {
            QuizHeader(onBack: back, onClose: close)

            ScrollView {
                content
                    .id(stage)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 720, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(BrainTraceBackground())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheet) { item in
            switch item {
            case .submit:
                QuizSubmitSheet(quiz: working, onSubmit: submit, onCancel: { sheet = nil })
                    .quizSheetStyle()
            case .share(let id):
                if let quiz = store.quiz(id) {
                    QuizShareSheet(quiz: quiz,
                                   onUseInRoom: { sheet = nil; roomQuiz = quiz },
                                   onClose: { sheet = nil })
                        .quizSheetStyle()
                }
            case .draftSaved:
                QuizDraftSavedSheet(quiz: working,
                                    onMyQuizzes: { sheet = nil; resetToMyQuizzes() },
                                    onKeepEditing: { sheet = nil })
                    .quizSheetStyle()
            }
        }
        .navigationDestination(item: $roomQuiz) { quiz in
            CreateRoomView(showsCancel: false, quiz: quiz)
        }
        .task { await store.refreshReviews() }   // pick up admin decisions (Feature 14)
    }

    // MARK: - Screens

    @ViewBuilder private var content: some View {
        switch stage {
        case .myQuizzes:
            MyQuizzesScreen(quizzes: store.quizzes, message: store.reviewMessage,
                            onNew: newQuiz, onOpen: open,
                            onDelete: { store.remove($0.id) })

        case .setup:
            QuizSetupScreen(quiz: $working) { commit(); go(.editor(nil)) }

        case .editor(let index):
            let number = (index ?? working.questions.count) + 1
            QuizEditorScreen(
                question: question(at: index),
                number: number,
                total: max(working.questions.count, number),
                onSave: { saveQuestion($0, at: index) },
                onCancel: cancelEditor
            )

        case .list:
            QuizListScreen(
                quiz: working,
                onOpenQuestion: { go(.editor($0)) },
                onAddQuestion: { go(.editor(nil)) },
                onSend: { sheet = .submit }
            )

        case .pending:
            QuizPendingScreen(
                quiz: working,
                onShare: { sheet = .share(working.id) },
                onMyQuizzes: resetToMyQuizzes
            )
        }
    }

    /// The question being edited, or a blank one for "Add a question".
    private func question(at index: Int?) -> QuizQuestionDraft {
        if let index, working.questions.indices.contains(index) {
            return working.questions[index]
        }
        return QuizQuestionDraft()
    }

    // MARK: - Navigation

    private func go(_ next: Stage) {
        history.append(stage)
        stage = next
    }

    private func back() {
        if let previous = history.popLast() {
            stage = previous
        } else {
            dismiss()
        }
    }

    private func close() {
        switch stage {
        case .setup, .editor, .list:
            if working.isNamed {
                commit()
                sheet = .draftSaved
            } else {
                resetToMyQuizzes()
            }
        case .myQuizzes, .pending:
            dismiss()
        }
    }

    private func resetToMyQuizzes() {
        history = []
        stage = .myQuizzes
    }

    // MARK: - Actions

    private func newQuiz() {
        working = QuizDraft()
        go(.setup)
    }

    private func open(_ quiz: QuizDraft) {
        switch quiz.status {
        case .draft, .rejected:
            working = quiz
            go(quiz.questions.isEmpty ? .setup : .list)
        case .pending:
            working = quiz
            go(.pending)
        case .approved:
            sheet = .share(quiz.id)
        }
    }

    private func saveQuestion(_ question: QuizQuestionDraft, at index: Int?) {
        var saved = question
        if let index, working.questions.indices.contains(index) {
            // Really changed: the admin's comment is dealt with.
            if saved != working.questions[index] { saved.reviewNote = nil }
            working.questions[index] = saved
        } else {
            if saved.title.isEmpty { saved.title = "Question \(working.questions.count + 1)" }
            working.questions.append(saved)
        }
        commit()
        if history.last == .list {
            back()
        } else {
            stage = .list
        }
    }

    private func cancelEditor() {
        if working.questions.isEmpty, history.last == .setup {
            back()
        } else if history.last == .list {
            back()
        } else {
            stage = working.questions.isEmpty ? .setup : .list
        }
    }

    private func submit() {
        commit()
        store.submit(working.id)
        working = store.quiz(working.id) ?? working
        sheet = nil
        history = [.myQuizzes]
        stage = .pending
    }

    /// Saves the quiz being edited into the store (adds it the first time).
    private func commit() {
        if store.quiz(working.id) != nil {
            store.update(working)
        } else {
            store.add(working)
        }
    }
}

// MARK: - Header

/// "‹ Back   Brain Trace   Close" bar from the Figma frames.
struct QuizHeader: View {
    let onBack: () -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Text("Brain Trace")
                .font(.headline)
                .foregroundStyle(Color.btInk)

            HStack {
                Button(action: onBack) {
                    Label("Back", systemImage: "chevron.left")
                        .font(.subheadline)
                }
                Spacer()
                Button("Close", action: onClose)
                    .font(.subheadline)
            }
            .foregroundStyle(Color.btPrimary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

extension View {
    /// Cream sheet with a medium height, like the Figma sheets.
    func quizSheetStyle() -> some View {
        self
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color.btBackground)
    }
}

#Preview {
    NavigationStack { QuizCreatorFlow() }
        .previewEnvironment()
}
