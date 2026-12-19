import SwiftUI

enum QuestionSource: String, CaseIterable, Identifiable {
    case builtIn = "Built-in"
    case own = "My own"

    var id: String { rawValue }
}

struct CreateRoomView: View {
    @Binding var path: [PlayRoute]
    @EnvironmentObject private var quiz: QuizStore

    @State private var source: QuestionSource
    @State private var subject: QuizSubject = .logic
    @State private var topicName = ""
    @State private var length = 10
    @State private var size = 4
    @State private var ceiling = 4.0
    @State private var generated: [QuizQuestion] = []
    @State private var showEditor = false
    @State private var editingIndex: Int?

    private let lengths = [5, 10]
    private let sizes = [2, 3, 4, 8, 16]
    private let minOwnQuestions = 2

    init(path: Binding<[PlayRoute]>, startWithOwnQuestions: Bool = false) {
        _path = path
        _source = State(initialValue: startWithOwnQuestions ? .own : .builtIn)
    }

    private var level: Int { Int(ceiling.rounded()) }
    private var lowest: Int { max(1, level - 2) }
    private var available: Int { QuizBank.poolSize(subject: subject, ceiling: level) }
    private var plannedCount: Int { min(length, available) }

    /// Changes whenever a setting changes, so old generated questions are dropped.
    private var settingsKey: String { "\(subject.rawValue)-\(length)-\(level)" }

    private var editingQuestion: QuizQuestion? {
        guard let i = editingIndex, quiz.draftQuestions.indices.contains(i) else { return nil }
        return quiz.draftQuestions[i]
    }

    private var canCreate: Bool {
        source == .builtIn || quiz.draftQuestions.count >= minOwnQuestions
    }

    private var subjectSubtitle: String {
        if subject == .other { return "Any topic you like" }
        return source == .own ? "Label for your quiz" : "Reasoning and evidence"
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                RoomHeader(onBack: { if !path.isEmpty { path.removeLast() } })

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Make room for ideas")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(.btInk)
                            Text("You're the host. Set the tone.")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 8)

                        Picker("Questions", selection: $source) {
                            ForEach(QuestionSource.allCases) { s in
                                Text(s.rawValue).tag(s)
                            }
                        }
                        .pickerStyle(.segmented)

                        settingsCard

                        Text("Room size")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.btInk)

                        HStack(spacing: 10) {
                            ForEach(sizes, id: \.self) { n in
                                Button {
                                    size = n
                                } label: {
                                    Text("\(n)")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(size == n ? .white : .btInk)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(size == n ? Color.btButtonGreen : Color.white)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text("Players: minimum 2 · Best with 2-4 · Scale up to 16")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)

                        if source == .builtIn {
                            difficultyCard
                            builtInStatusCard

                            VStack(spacing: 10) {
                                Button("Generate with AI") {
                                    generated = QuizBank.pick(subject: subject, ceiling: level, count: length)
                                }
                                .buttonStyle(BTButtonStyle())

                                Button("Create room", action: create)
                                    .buttonStyle(BTButtonStyle())
                            }
                        } else {
                            ownQuestionsCard

                            Button("Create room", action: create)
                                .buttonStyle(BTButtonStyle())
                                .disabled(!canCreate)
                                .opacity(canCreate ? 1 : 0.5)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 110)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: settingsKey) { generated = [] }
        .sheet(isPresented: $showEditor) {
            QuizQuestionEditor(subject: subject, initial: editingQuestion) { question in
                if let i = editingIndex, quiz.draftQuestions.indices.contains(i) {
                    quiz.draftQuestions[i] = question
                } else {
                    quiz.draftQuestions.append(question)
                }
            }
        }
    }

    // MARK: Pieces

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingRow(icon: "doc.on.doc", title: "Subject", subtitle: subjectSubtitle) {
                Menu {
                    ForEach(QuizSubject.allCases) { s in
                        Button(s.rawValue) { subject = s }
                    }
                } label: {
                    menuLabel(subject.rawValue)
                }
                .fixedSize()
            }

            if source == .own && subject == .other {
                HStack(spacing: 12) {
                    Image(systemName: "tag")
                        .foregroundColor(.btTealText)
                    TextField("Topic name, e.g. Football", text: $topicName)
                        .font(.system(size: 14))
                        .foregroundColor(.btInk)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.btMintFill.opacity(0.6)))
            }

            if source == .builtIn {
                settingRow(icon: "slider.horizontal.3", title: "Match length",
                           subtitle: "About \(max(1, plannedCount / 2)) minutes") {
                    Menu {
                        ForEach(lengths, id: \.self) { n in
                            Button("\(n) questions") { length = n }
                        }
                    } label: {
                        menuLabel("\(length) questions")
                    }
                    .fixedSize()
                }
            }
        }
        .btCard()
    }

    /// A menu title that never wraps onto two lines.
    private func menuLabel(_ text: String) -> some View {
        HStack(spacing: 4) {
            Text(text)
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 11))
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundColor(.btTealText)
    }

    private var difficultyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Difficulty ceiling")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btInk)
                Spacer()
                Text("Level \(level)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.btTealText)
            }

            Slider(value: $ceiling, in: 1...4, step: 1)
                .tint(.btButtonGreen)

            HStack {
                Text("Foundation")
                Spacer()
                Text("Advanced")
            }
            .font(.system(size: 11))
            .foregroundColor(.gray)

            Text("Levels \(lowest)–\(level)")
                .font(.system(size: 12))
                .foregroundColor(.gray)
        }
        .btCard()
    }

    private var builtInStatusCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            if generated.isEmpty {
                Text("Questions are prepared when you create the room.")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.btInk)
            } else {
                Text("✓ \(generated.count) questions ready · \(subject.rawValue) · Levels \(lowest)–\(level)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.btInk)
            }

            Text("Drawn from the built-in question bank.")
                .font(.system(size: 12))
                .foregroundColor(.gray)

            if plannedCount < length {
                Text("Only \(available) questions exist for these levels, so the match will be shorter.")
                    .font(.system(size: 12))
                    .foregroundColor(.btPurpleText)
            }
        }
        .btCard(fill: .btMintFill)
    }

    private var ownQuestionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your questions · \(quiz.draftQuestions.count)")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.btInk)

            if quiz.draftQuestions.count < minOwnQuestions {
                Text(quiz.draftQuestions.isEmpty
                     ? "Add at least \(minOwnQuestions) questions and mark the correct answer for each. Players see them in the order you write them."
                     : "Add \(minOwnQuestions - quiz.draftQuestions.count) more question to continue.")
                    .font(.system(size: 13))
                    .foregroundColor(.btPurpleText)
            }

            ForEach(Array(quiz.draftQuestions.enumerated()), id: \.element.id) { index, question in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.btTealText)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.btMintFill))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(question.text)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.btInk)
                            .lineLimit(2)
                        Text("Correct: \(correctText(question))")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    Button {
                        editingIndex = index
                        showEditor = true
                    } label: {
                        Image(systemName: "pencil")
                            .foregroundColor(.btTealText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Edit question")

                    Button {
                        quiz.draftQuestions.remove(at: index)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundColor(Color(red: 0.72, green: 0.27, blue: 0.27))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete question")
                }
            }

            Button {
                editingIndex = nil
                showEditor = true
            } label: {
                Label("Add a question", systemImage: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.btTealText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.btMintFill))
            }
            .buttonStyle(.plain)
        }
        .btCard()
    }

    private func correctText(_ question: QuizQuestion) -> String {
        question.options.indices.contains(question.correctIndex) ? question.options[question.correctIndex] : ""
    }

    private func settingRow<Control: View>(icon: String, title: String, subtitle: String,
                                           @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.btTealText)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.btMintFill))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.btInk)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }

            Spacer(minLength: 8)
            control()
        }
    }

    // MARK: Action

    private func create() {
        if source == .own {
            guard quiz.draftQuestions.count >= minOwnQuestions else { return }
            let name = subject == .other ? topicName.trimmingCharacters(in: .whitespacesAndNewlines) : ""
            quiz.createRoom(subject: subject, ceiling: 4, capacity: size,
                            questions: quiz.draftQuestions, topicName: name)
            quiz.draftQuestions = []
        } else {
            let questions = generated.isEmpty
                ? QuizBank.pick(subject: subject, ceiling: level, count: length)
                : generated
            quiz.createRoom(subject: subject, ceiling: level, capacity: size, questions: questions)
        }
        path = [.lobby]
    }
}
