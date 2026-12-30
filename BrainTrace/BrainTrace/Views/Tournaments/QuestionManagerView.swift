//
//  QuestionManagerView.swift
//  BrainTrace
//
//  Created by BP-36-201-10 on 12/12/2026.
//
import SwiftUI
import Combine

struct QuestionManagerView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var editing: TournamentQuestion?
    @State private var editMode: EditMode = .inactive
    @State private var errorMessage: String?

    private var tournament: Tournament? { store.tournament(tournamentID) }
    private var isLocked: Bool { tournament.map { !store.canEditQuestions($0) } ?? true }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: { dismiss() })

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Questions")
                            .btFont(size: 30, weight: .semibold)
                            .foregroundColor(.btInk)
                        Spacer()
                        if !(tournament?.questions.isEmpty ?? true) && !isLocked {
                            Button(editMode.isEditing ? "Done" : "Reorder") {
                                withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                            }
                            .btFont(size: 15, weight: .medium)
                            .foregroundColor(.btTealText)
                        }
                    }
                    Text("\(tournament?.title ?? "") · \(tournament?.questions.count ?? 0) questions")
                        .font(.subheadline)
                        .foregroundColor(.btMuted)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 8)

                if isLocked {
                    Text("Questions are locked because this tournament has started or finished.")
                        .btFont(size: 12)
                        .foregroundColor(.btPurpleText)
                        .btCard(fill: .btLavenderFill)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }

                questionList

                Button("Add question") { editing = TournamentQuestion() }
                    .buttonStyle(BTButtonStyle())
                    .disabled(isLocked)
                    .opacity(isLocked ? 0.4 : 1)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.editMode, $editMode)
        .sheet(item: $editing) { question in
            QuestionEditorView(tournamentID: tournamentID, question: question)
        }
        .alert(
            "Something went wrong",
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

    @ViewBuilder
    private var questionList: some View {
        if let t = tournament, !t.questions.isEmpty {
            List {
                ForEach(Array(t.questions.enumerated()), id: \.element.id) { index, question in
                    Button {
                        editing = question
                    } label: {
                        row(index, question)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLocked)
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: 16).fill(Color.btSurface).padding(.vertical, 3)
                    )
                    .listRowSeparator(.hidden)
                }
                .onDelete { offsets in
                    run { try store.deleteQuestions(at: offsets, in: tournamentID) }
                }
                .onMove { source, destination in
                    run { try store.moveQuestions(from: source, to: destination, in: tournamentID) }
                }
                .deleteDisabled(isLocked)
                .moveDisabled(isLocked)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "list.bullet.rectangle")
                    .btFont(size: 32)
                    .foregroundColor(.btTealText)
                Text("No questions yet")
                    .font(.headline)
                    .foregroundColor(.btInk)
                Text("Add the first question to get this tournament ready.")
                    .font(.subheadline)
                    .foregroundColor(.btMuted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func row(_ index: Int, _ question: TournamentQuestion) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(index + 1)")
                .btFont(size: 13, weight: .bold)
                .foregroundColor(.btTealText)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.btMintFill))

            VStack(alignment: .leading, spacing: 4) {
                Text(question.text)
                    .btFont(size: 14, weight: .semibold)
                    .foregroundColor(.btInk)
                    .lineLimit(2)
                if question.options.indices.contains(question.correctIndex) {
                    Text("Correct: \(question.options[question.correctIndex])")
                        .btFont(size: 12)
                        .foregroundColor(.btMuted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
    }

    private func run(_ action: () throws -> Void) {
        do { try action() } catch { errorMessage = error.localizedDescription }
    }
}

// MARK: - Add / edit one question

struct QuestionEditorView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let questionID: UUID
    private let isNew: Bool
    private let letters = ["A", "B", "C", "D"]

    @State private var text: String
    @State private var options: [String]        // always 4 fields; empty ones are ignored
    @State private var correct: Int
    @State private var explanationTitle: String
    @State private var explanation: String
    @State private var tipTitle: String
    @State private var tip: String
    @State private var errorMessage: String?

    init(tournamentID: UUID, question: TournamentQuestion) {
        self.tournamentID = tournamentID
        questionID = question.id
        isNew = question.text.isEmpty

        var padded = question.options
        while padded.count < 4 { padded.append("") }

        _text = State(initialValue: question.text)
        _options = State(initialValue: Array(padded.prefix(4)))
        _correct = State(initialValue: question.correctIndex)
        _explanationTitle = State(initialValue: question.explanationTitle)
        _explanation = State(initialValue: question.explanation)
        _tipTitle = State(initialValue: question.tipTitle)
        _tip = State(initialValue: question.tip)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Question") {
                    TextField("Write the question", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }
                .listRowBackground(Color.btSurface)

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
                .listRowBackground(Color.btSurface)

                Section("Shown after answering (optional)") {
                    TextField("Why it's right: title", text: $explanationTitle)
                    TextField("Why it's right", text: $explanation, axis: .vertical)
                        .lineLimit(2...6)
                    TextField("Tip: title", text: $tipTitle)
                    TextField("Tip: why the others are wrong", text: $tip, axis: .vertical)
                        .lineLimit(2...6)
                }
                .listRowBackground(Color.btSurface)
            }
            .btListStyle()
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
        // Keep only the options that have text, and follow the correct one to its new position.
        var kept: [String] = []
        var newCorrect: Int?
        for (i, option) in options.enumerated() {
            let trimmed = option.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if i == correct { newCorrect = kept.count }
            kept.append(trimmed)
        }

        guard let newCorrect else {
            errorMessage = "Mark a correct answer that has text."
            return
        }

        let question = TournamentQuestion(id: questionID, text: text, options: kept, correctIndex: newCorrect,
                                explanationTitle: explanationTitle, explanation: explanation,
                                tipTitle: tipTitle, tip: tip)

        do {
            try store.saveQuestion(question, in: tournamentID)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
