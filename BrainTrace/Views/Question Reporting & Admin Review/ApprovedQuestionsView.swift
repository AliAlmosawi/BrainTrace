//
//  ApprovedQuestionsView.swift
//  BrainTrace
//
//  Feature 14 · Question Reporting & Admin Review (Sayed Ali).
//  Every question an admin approved into the game (Firestore questionBank), by subject.
//  An admin can take one back out: new rooms stop using it straight away. Removing
//  a fixed built-in question brings back the original wording.
//

import SwiftUI

struct ApprovedQuestionsView: View {
    @State private var pool = QuestionPool.shared
    @State private var pendingRemoval: PooledQuestion?
    @State private var isRemoving = false
    @State private var errorMessage: String?

    private var subjects: [(subject: QuizSubject, questions: [PooledQuestion])] {
        QuizSubject.allCases.compactMap { subject in
            let questions = pool.approved.values
                .filter { $0.subject == subject || QuestionPool.isFixOfBuiltIn($0.key) && subject == .logic }
                .sorted { $0.level != $1.level ? $0.level < $1.level : $0.text < $1.text }
            return questions.isEmpty ? nil : (subject, questions)
        }
    }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    BTEyebrow(text: "ADMIN WORKSPACE")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Questions in the game.")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text("Everything you approved. Remove a question and new rooms stop using it.")
                            .foregroundStyle(Color.btMuted)
                    }

                    if let errorMessage {
                        BTErrorText(message: errorMessage)
                    }

                    if subjects.isEmpty {
                        Text("No approved questions yet. Rooms use the built-in Logic questions.")
                            .font(.subheadline)
                            .foregroundStyle(Color.btMuted)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
                    }

                    ForEach(subjects, id: \.subject) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            BTSectionTitle(text: "\(group.subject.rawValue.uppercased()) · \(group.questions.count)")
                            ForEach(group.questions, id: \.key) { question in
                                card(question)
                            }
                        }
                    }
                }
                .btReadableWidth()
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .task {
            pool.startListening()
            await pool.refresh()
        }
        .alert(pendingRemoval.map { QuestionPool.isFixOfBuiltIn($0.key) ? "Undo this fix?" : "Remove this question?" } ?? "",
               isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } })) {
            if let question = pendingRemoval {
                Button(QuestionPool.isFixOfBuiltIn(question.key) ? "Undo fix" : "Remove", role: .destructive) {
                    remove(question)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let question = pendingRemoval {
                Text(QuestionPool.isFixOfBuiltIn(question.key)
                     ? "New rooms go back to the original wording of this question."
                     : "New rooms stop using it. Matches already running keep their questions.")
            }
        }
    }

    private func card(_ question: PooledQuestion) -> some View {
        let isFix = QuestionPool.isFixOfBuiltIn(question.key)
        return VStack(alignment: .leading, spacing: 8) {
            Text(question.text)
                .bold()
                .foregroundStyle(Color.btInk)
                .fixedSize(horizontal: false, vertical: true)
            Text("Answer: " + (question.options.indices.contains(question.correctIndex)
                               ? question.options[question.correctIndex] : "?"))
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
            Text(isFix ? "Fixed built-in question · Level \(question.level)" : "Level \(question.level)")
                .font(.caption)
                .foregroundStyle(Color.btMuted)
            Button(isFix ? "Undo fix" : "Remove from game") { pendingRemoval = question }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.bpRoseText)
                .disabled(isRemoving)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
    }

    private func remove(_ question: PooledQuestion) {
        isRemoving = true
        errorMessage = nil
        Task {
            do {
                try await pool.remove(question.key)
            } catch {
                errorMessage = ReviewError(error).localizedDescription
            }
            isRemoving = false
        }
    }
}

#Preview {
    NavigationStack { ApprovedQuestionsView() }
}
