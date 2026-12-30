//
//  QuestionManagerView.swift
//  BrainTrace
//
//  Created by BP-36-201-10 on 12/12/2026.
//
//  Admin: the tournament's question pool. Each round takes the next unused questions.
//  Five types (multiple choice, true/false, fill in the blank, pick all, put in order),
//  quick "Save & add another", duplicate, and import from the built-in question bank.
//

import SwiftUI

struct QuestionManagerView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var editing: TournamentQuestion?
    @State private var showImport = false
    @State private var editMode: EditMode = .inactive
    @State private var errorMessage: String?

    private var tournament: Tournament? { store.tournament(tournamentID) }
    private var isLocked: Bool { tournament.map { !store.canEditQuestions($0) } ?? true }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: { dismiss() })

                header

                if isLocked {
                    Text("Questions are locked because this tournament has finished or was cancelled.")
                        .btFont(size: 12)
                        .foregroundColor(.btPurpleText)
                        .btCard(fill: .btLavenderFill)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }

                questionList

                HStack(spacing: 10) {
                    Menu {
                        ForEach(QuestionKind.allCases) { kind in
                            Button { editing = .template(kind) } label: {
                                Label(kind.title, systemImage: kind.icon)
                            }
                        }
                    } label: {
                        Label("Add question", systemImage: "plus")
                    }
                    .buttonStyle(BTButtonStyle())

                    Button { showImport = true } label: {
                        Label("From bank", systemImage: "tray.and.arrow.down")
                    }
                    .buttonStyle(BTButtonStyle(kind: .secondary))
                }
                .disabled(isLocked)
                .opacity(isLocked ? 0.4 : 1)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.editMode, $editMode)
        .hostsTournaments()
        .sheet(item: $editing) { question in
            QuestionEditorView(tournamentID: tournamentID, question: question)
        }
        .sheet(isPresented: $showImport) {
            if let t = tournament {
                QuestionBankImportView(tournament: t)
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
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
            if let t = tournament {
                let players = t.hasStarted ? t.bracketPlayerIDs.count : store.joinedPlayerIDs(in: t).count
                let needed = max(1, t.roundsNeeded(for: max(players, 2))) * t.questionsPerRound
                Text("\(t.questions.count) in the pool · \(t.questionsPerRound) per round · about \(needed) needed for \(max(players, 2)) players")
                    .font(.subheadline)
                    .foregroundColor(t.questions.count < needed ? .btWarmText : .btMuted)
                // Count of each type, so it's easy to see the mix.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(QuestionKind.allCases) { kind in
                            let count = t.questions.filter { $0.kind == kind }.count
                            if count > 0 {
                                BadgePill(text: "\(kind.shortTitle) · \(count)", style: .mint)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var questionList: some View {
        if let t = tournament, !t.questions.isEmpty {
            List {
                ForEach(Array(t.questions.enumerated()), id: \.element.id) { index, question in
                    let used = t.isUsed(question)
                    Button {
                        editing = question
                    } label: {
                        row(index, question, used: used)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLocked || used)
                    .contextMenu {
                        if !isLocked {
                            Button { run { try store.duplicateQuestion(question, in: tournamentID) } } label: {
                                Label("Duplicate", systemImage: "plus.square.on.square")
                            }
                        }
                    }
                    .swipeActions(edge: .leading) {
                        if !isLocked {
                            Button { run { try store.duplicateQuestion(question, in: tournamentID) } } label: {
                                Label("Duplicate", systemImage: "plus.square.on.square")
                            }
                            .tint(.btButtonGreen)
                        }
                    }
                    .deleteDisabled(isLocked || used)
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
                Text("Add your own, or import ready-made ones from the question bank.")
                    .font(.subheadline)
                    .foregroundColor(.btMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func row(_ index: Int, _ question: TournamentQuestion, used: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(index + 1)")
                .btFont(size: 13, weight: .bold)
                .foregroundColor(.btTealText)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.btMintFill))

            VStack(alignment: .leading, spacing: 4) {
                Label(question.kind.title, systemImage: question.kind.icon)
                    .btFont(size: 10, weight: .semibold)
                    .foregroundColor(.btTealText)
                Text(question.text)
                    .btFont(size: 14, weight: .semibold)
                    .foregroundColor(.btInk)
                    .lineLimit(2)
                Text("Answer: \(question.answerSummary)")
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if used {
                Image(systemName: "lock.fill")
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
                    .accessibilityLabel("Already played")
            }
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

    @State private var question: TournamentQuestion
    @State private var isNew: Bool
    @State private var errorMessage: String?
    @State private var savedCount = 0

    init(tournamentID: UUID, question: TournamentQuestion) {
        self.tournamentID = tournamentID
        _question = State(initialValue: question)
        _isNew = State(initialValue: question.text.isEmpty)
    }

    private var maxOptions: Int { question.kind == .ordering ? 6 : 6 }

    var body: some View {
        NavigationStack {
            Form {
                Section("Type") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(QuestionKind.allCases) { kind in
                                Button { change(to: kind) } label: {
                                    Label(kind.title, systemImage: kind.icon)
                                        .btFont(size: 13, weight: .semibold)
                                        .foregroundColor(question.kind == kind ? .white : .btTealText)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Capsule().fill(question.kind == kind ? Color.btButtonGreen : Color.btMintFill))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(question.kind == kind ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowBackground(Color.btSurface)

                Section {
                    TextField(question.kind == .trueFalse ? "Write a statement" : "Write the question",
                              text: $question.text, axis: .vertical)
                        .lineLimit(3...8)
                    if question.kind == .fillBlank {
                        Button {
                            question.text += (question.text.hasSuffix(" ") || question.text.isEmpty ? "" : " ") + TournamentQuestion.blank + " "
                        } label: {
                            Label("Insert blank ( ___ )", systemImage: "character.cursor.ibeam")
                        }
                    }
                } header: {
                    Text(question.kind == .trueFalse ? "Statement" : "Question")
                } footer: {
                    Text(footer)
                }
                .listRowBackground(Color.btSurface)

                answersSection

                Section("Shown after answering (optional)") {
                    TextField("Why it's right: title", text: $question.explanationTitle)
                    TextField("Why it's right", text: $question.explanation, axis: .vertical)
                        .lineLimit(2...6)
                    TextField("Tip: title", text: $question.tipTitle)
                    TextField("Tip: why the others are wrong", text: $question.tip, axis: .vertical)
                        .lineLimit(2...6)
                }
                .listRowBackground(Color.btSurface)

                if isNew {
                    Section {
                        Button {
                            save(addAnother: true)
                        } label: {
                            Label("Save and add another", systemImage: "plus.circle")
                        }
                        if savedCount > 0 {
                            Text("✓ \(savedCount) saved")
                                .foregroundStyle(Color.btPrimary)
                        }
                    }
                    .listRowBackground(Color.btSurface)
                }
            }
            .btListStyle()
            .navigationTitle(isNew ? "New question" : "Edit question")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(savedCount > 0 ? "Done" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(addAnother: false) }
                }
            }
            .alert(
                "Can't save yet",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .tint(.btTealText)
    }

    private var footer: String {
        switch question.kind {
        case .fillBlank: "Put ___ where the missing word goes, e.g. “Water boils at ___ °C.”"
        case .trueFalse: "Players decide whether the statement is true or false."
        default: ""
        }
    }

    // MARK: Answers for each type

    @ViewBuilder
    private var answersSection: some View {
        switch question.kind {
        case .multipleChoice:
            Section {
                optionFields(marker: { i in
                    Button { question.correctIndex = i } label: {
                        Image(systemName: question.correctIndex == i ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(.btTealText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(question.correctIndex == i ? "Correct answer" : "Mark as correct")
                })
            } header: {
                Text("Answer options")
            } footer: {
                Text("Tap the circle next to the correct answer. Empty options are left out.")
            }
            .listRowBackground(Color.btSurface)

        case .multiSelect:
            Section {
                optionFields(marker: { i in
                    Button {
                        if question.correctIndices.contains(i) { question.correctIndices.removeAll { $0 == i } }
                        else { question.correctIndices.append(i) }
                    } label: {
                        Image(systemName: question.correctIndices.contains(i) ? "checkmark.square.fill" : "square")
                            .foregroundColor(.btTealText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(question.correctIndices.contains(i) ? "Correct" : "Mark as correct")
                })
            } header: {
                Text("Answer options")
            } footer: {
                Text("Tick every correct answer. Players must pick exactly these to score.")
            }
            .listRowBackground(Color.btSurface)

        case .trueFalse:
            Section("The statement is") {
                Picker("Answer", selection: $question.correctIndex) {
                    Text("True").tag(0)
                    Text("False").tag(1)
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.btSurface)

        case .fillBlank:
            Section {
                ForEach(Array(question.acceptedAnswers.indices), id: \.self) { i in
                    HStack {
                        TextField(i == 0 ? "Answer" : "Also accept (optional)", text: binding(\.acceptedAnswers, i))
                            .textInputAutocapitalization(.never)
                        if i > 0 {
                            removeButton { question.acceptedAnswers.remove(at: i) }
                        }
                    }
                }
                if question.acceptedAnswers.count < 5 {
                    Button { question.acceptedAnswers.append("") } label: {
                        Label("Accept another spelling", systemImage: "plus")
                    }
                }
            } header: {
                Text("Correct answer")
            } footer: {
                Text("Capitals, accents and extra spaces don't matter. Add other spellings like “10” and “ten”.")
            }
            .listRowBackground(Color.btSurface)

        case .ordering:
            Section {
                optionFields(marker: { i in
                    Text("\(i + 1)")
                        .btFont(size: 13, weight: .bold)
                        .foregroundColor(.btTealText)
                        .frame(width: 22)
                })
            } header: {
                Text("Items in the correct order")
            } footer: {
                Text("Write them first to last. Players see them shuffled and put them back in order.")
            }
            .listRowBackground(Color.btSurface)
        }
    }

    @ViewBuilder
    private func optionFields<Marker: View>(@ViewBuilder marker: @escaping (Int) -> Marker) -> some View {
        ForEach(Array(question.options.indices), id: \.self) { i in
            HStack(spacing: 12) {
                marker(i)
                TextField(question.kind == .ordering ? "Item \(i + 1)"
                          : "Answer \(tournamentOptionLetters[min(i, 5)])\(i < 2 ? "" : " (optional)")",
                          text: binding(\.options, i))
                if question.options.count > 2 {
                    removeButton { removeOption(i) }
                }
            }
        }
        if question.options.count < maxOptions {
            Button { question.options.append("") } label: {
                Label(question.kind == .ordering ? "Add item" : "Add option", systemImage: "plus")
            }
        }
    }

    private func removeButton(_ action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation { action() } }) {
            Image(systemName: "minus.circle.fill").foregroundColor(.btDanger)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove")
    }

    /// A text binding that stays safe if the row is removed.
    private func binding(_ path: WritableKeyPath<TournamentQuestion, [String]>, _ i: Int) -> Binding<String> {
        Binding(
            get: { question[keyPath: path].indices.contains(i) ? question[keyPath: path][i] : "" },
            set: { if question[keyPath: path].indices.contains(i) { question[keyPath: path][i] = $0 } }
        )
    }

    /// Removes an option and keeps the correct answer(s) pointing at the same text.
    private func removeOption(_ i: Int) {
        guard question.options.indices.contains(i) else { return }
        question.options.remove(at: i)
        if question.correctIndex == i { question.correctIndex = 0 }
        else if question.correctIndex > i { question.correctIndex -= 1 }
        question.correctIndices = question.correctIndices.filter { $0 != i }.map { $0 > i ? $0 - 1 : $0 }
    }

    /// Switching type keeps the question text and as much of the answers as makes sense.
    private func change(to kind: QuestionKind) {
        guard kind != question.kind else { return }
        let old = question
        var new = TournamentQuestion.template(kind)
        new.id = old.id
        new.text = old.text
        new.explanationTitle = old.explanationTitle
        new.explanation = old.explanation
        new.tipTitle = old.tipTitle
        new.tip = old.tip
        let reusable = old.kind != .trueFalse && old.kind != .fillBlank
        switch kind {
        case .multipleChoice, .multiSelect, .ordering:
            if reusable && old.options.count >= 2 { new.options = old.options }
            if kind == .multipleChoice { new.correctIndex = old.kind == .multiSelect ? (old.correctIndices.first ?? 0) : old.correctIndex }
            if kind == .multiSelect && old.kind == .multipleChoice { new.correctIndices = [old.correctIndex] }
        case .fillBlank:
            let answer = old.kind == .multipleChoice && old.options.indices.contains(old.correctIndex) ? old.options[old.correctIndex] : ""
            new.acceptedAnswers = [answer]
        case .trueFalse:
            break
        }
        question = new
    }

    private func save(addAnother: Bool) {
        do {
            try store.saveQuestion(question, in: tournamentID)
            if addAnother {
                savedCount += 1
                question = .template(question.kind)     // same type, blank form
            } else {
                dismiss()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Import from the question bank

struct QuestionBankImportView: View {
    let tournament: Tournament

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var subject: QuizSubject
    @State private var selected: Set<UUID> = []
    @State private var asTrueFalse = false
    @State private var errorMessage: String?

    init(tournament: Tournament) {
        self.tournament = tournament
        _subject = State(initialValue: tournament.quizSubject)
    }

    /// Built-in questions for the subject, minus ones already in this tournament.
    private var available: [Question] {
        let existing = Set(tournament.questions.map { $0.text.lowercased() })
        return (QuestionBank.bySubject[subject] ?? []).filter { !existing.contains($0.text.lowercased()) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Subject", selection: $subject) {
                        ForEach(QuizSubject.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Toggle("Turn into true or false", isOn: $asTrueFalse)
                    HStack {
                        Button("Pick 5 at random") { pickRandom(5) }
                        Spacer()
                        Button(selected.isEmpty ? "Select all" : "Clear") {
                            selected = selected.isEmpty ? Set(available.map(\.id)) : []
                        }
                    }
                    .buttonStyle(.borderless)
                } footer: {
                    Text(asTrueFalse ? "Each question becomes a statement using one of its answers; about half are true."
                                     : "Imported as multiple choice with their explanations. You can edit them afterwards.")
                }
                .listRowBackground(Color.btSurface)

                Section("\(available.count) available") {
                    ForEach(available) { q in
                        Button {
                            if selected.contains(q.id) { selected.remove(q.id) } else { selected.insert(q.id) }
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: selected.contains(q.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(.btTealText)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(q.text)
                                        .btFont(size: 14, weight: .semibold)
                                        .foregroundColor(.btInk)
                                    Text("Answer: \(q.options.indices.contains(q.correctIndex) ? q.options[q.correctIndex] : "?")")
                                        .btFont(size: 12)
                                        .foregroundColor(.btMuted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listRowBackground(Color.btSurface)
            }
            .btListStyle()
            .navigationTitle("Question bank")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: subject) { selected = [] }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(selected.count)", action: add)
                        .disabled(selected.isEmpty)
                }
            }
            .alert("Couldn't add", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .tint(.btTealText)
    }

    private func pickRandom(_ count: Int) {
        selected = Set(available.shuffled().prefix(count).map(\.id))
    }

    private func add() {
        let picked = available.filter { selected.contains($0.id) }
        let converted = picked.map { q -> TournamentQuestion in
            if asTrueFalse, q.options.count >= 2 {
                // Half the statements use the right answer (true), half a wrong one (false).
                let useRight = Bool.random()
                let wrong = q.options.indices.filter { $0 != q.correctIndex }
                let shown = useRight ? q.correctIndex : (wrong.randomElement() ?? q.correctIndex)
                let right = shown == q.correctIndex
                return TournamentQuestion(kind: .trueFalse,
                                          text: "\(q.text)\nAnswer: “\(q.options[shown])”",
                                          options: ["True", "False"],
                                          correctIndex: right ? 0 : 1,
                                          explanationTitle: right ? "That's right" : "The answer is “\(q.options[q.correctIndex])”",
                                          explanation: q.explanation)
            }
            return TournamentQuestion(kind: .multipleChoice, text: q.text, options: q.options,
                                      correctIndex: q.correctIndex, explanation: q.explanation)
        }
        do {
            try store.addQuestions(converted, to: tournament.id)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
