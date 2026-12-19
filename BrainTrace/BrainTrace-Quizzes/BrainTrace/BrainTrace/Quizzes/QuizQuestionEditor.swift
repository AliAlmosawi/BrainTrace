//
//  QuizQuestionEditor.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

import SwiftUI

struct QuizQuestionEditor: View {
    let subject: QuizSubject
    let onSave: (QuizQuestion) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var text: String
    @State private var options: [String]       // always 4 fields; empty ones are ignored
    @State private var correct: Int
    @State private var why: String
    @State private var hint: String
    @State private var errorMessage: String?

    private let isNew: Bool
    private let letters = ["A", "B", "C", "D"]

    init(subject: QuizSubject, initial: QuizQuestion?, onSave: @escaping (QuizQuestion) -> Void) {
        self.subject = subject
        self.onSave = onSave
        isNew = initial == nil

        var padded = initial?.options ?? ["", "", "", ""]
        while padded.count < 4 { padded.append("") }

        _text = State(initialValue: initial?.text ?? "")
        _options = State(initialValue: Array(padded.prefix(4)))
        _correct = State(initialValue: initial?.correctIndex ?? 0)
        _why = State(initialValue: initial?.why ?? "")
        _hint = State(initialValue: initial?.hint ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Question") {
                    TextField("Write the question", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }

                Section {
                    ForEach(0..<4, id: \.self) { i in
                        HStack(spacing: 12) {
                            Button {
                                correct = i
                            } label: {
                                Image(systemName: correct == i ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(.btTealText)
                            }
                            .buttonStyle(.plain)

                            TextField(i < 2 ? "Answer \(letters[i])" : "Answer \(letters[i]) (optional)",
                                      text: $options[i])
                        }
                    }
                } header: {
                    Text("Answer options")
                } footer: {
                    Text("Tap the circle next to the correct answer.")
                }

                Section("Shown to players (optional)") {
                    TextField("Hint", text: $hint, axis: .vertical)
                        .lineLimit(1...4)
                    TextField("Why the answer works", text: $why, axis: .vertical)
                        .lineLimit(2...6)
                }
            }
            .navigationTitle(isNew ? "New question" : "Edit question")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                }
            }
            .alert(
                "Can't save yet",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .tint(.btTealText)
    }

    private func save() {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else {
            errorMessage = "Write the question first."
            return
        }

        // Keep only the options that have text, and follow the correct one to its new position.
        var kept: [String] = []
        var newCorrect: Int?
        for (i, option) in options.enumerated() {
            let trimmed = option.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if i == correct { newCorrect = kept.count }
            kept.append(trimmed)
        }

        guard kept.count >= 2 else {
            errorMessage = "Add at least two answer options."
            return
        }
        guard let newCorrect else {
            errorMessage = "Mark the correct answer. It needs some text."
            return
        }

        onSave(QuizQuestion(subject: subject, level: 2, text: question, options: kept,
                            correctIndex: newCorrect,
                            hint: hint.trimmingCharacters(in: .whitespacesAndNewlines),
                            why: why.trimmingCharacters(in: .whitespacesAndNewlines),
                            purpose: "", topic: "Written by the host", isCustom: true))
        dismiss()
    }
}
