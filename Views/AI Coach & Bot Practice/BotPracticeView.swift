import SwiftUI

struct BotPracticeView: View {
    private enum Stage { case setup, question, feedback, complete }

    private struct AnswerRecord: Identifiable {
        let id = UUID()
        let question: Question
        let chosen: Int
        let correct: Bool
    }

    private struct OtherNote: Identifiable {
        let id: String      // the option letter
        let text: String
    }

    private let totalQuestions = 3
    private let letters = ["A", "B", "C", "D"]

    @Environment(\.dismiss) private var dismiss

    @ObservedObject var engine: AdaptiveDifficultyEngine
    @ObservedObject var progress: PracticeProgress
    var onShowCoach: () -> Void

    @State private var stage: Stage
    @State private var guided: Bool
    @State private var index = 0
    @State private var question: Question
    @State private var usedTexts: Set<String> = []   // questions already asked this run
    @State private var subject: QuizSubject = .logic
    @State private var pool = QuestionPool.shared
    @State private var selected: Int?
    @State private var answers: [AnswerRecord] = []
    /// Integration: the practice bot really plays (BotPlayer): one result per question.
    @State private var botAnswers: [Bool] = []
    private var botCorrect: Int { botAnswers.filter { $0 }.count }
    @State private var hintStep = 0
    @State private var hintText: String?
    @State private var loadingHint = false
    @State private var hintsUsed = 0
    @State private var showTopicAlert = false
    @State private var showLeaveAlert = false
    @State private var leaveGoesToSetup = false
    @State private var showCoachSheet = false
    @State private var reportTarget: ReportTarget?

    init(engine: AdaptiveDifficultyEngine,
         progress: PracticeProgress,
         startGuided: Bool = false,
         onShowCoach: @escaping () -> Void = {}) {
        self.engine = engine
        self.progress = progress
        self.onShowCoach = onShowCoach
        _guided = State(initialValue: startGuided)
        _stage = State(initialValue: startGuided ? .question : .setup)
        _question = State(initialValue: QuestionBank.next(for: engine.current))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch stage {
                case .setup: setupScreen
                case .question: questionScreen
                case .feedback: feedbackScreen
                case .complete: completeScreen
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(PracticeBackground().ignoresSafeArea())
        .alert("Choose a topic", isPresented: $showTopicAlert) {
            ForEach(practiceSubjects) { option in
                Button(option == subject ? "\(option.rawValue) ✓" : option.rawValue) { subject = option }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(topicMessage)
        }
        .task {
            pool.startListening()
        }
        .alert("Leave this practice?", isPresented: $showLeaveAlert) {
            Button("Leave", role: .destructive) { leaveGoesToSetup ? leaveSession() : dismiss() }
            Button("Keep practicing", role: .cancel) {}
        } message: {
            Text("Your answers in this run won't be saved.")
        }
        .coachHintSheet(isPresented: $showCoachSheet,
                        question: question,
                        timerLine: "No timer · take your time")
        .sheet(item: $reportTarget) { target in
            ReportQuestionSheet(target: target) { reportTarget = nil }
        }
    }

    // MARK: - 01 Set up solo practice
    private var setupScreen: some View {
        VStack(alignment: .leading, spacing: 16) {
            PracticeHeader(leadingSystemImage: "sparkles",   // opens the AI Coach
                           leadingAction: onShowCoach,
                           trailingTitle: "Close",
                           trailingAction: { dismiss() })

            VStack(alignment: .leading, spacing: 6) {
                PracticeTag(text: "SOLO PRACTICE")
                Text("Meet your practice bot.")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(Color.btTextDark)
                Text("Build confidence before your next multiplayer match.")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)
            }
            .padding(.top, 12)

            VStack(alignment: .leading, spacing: 10) {
                Text("LOW PRESSURE. REAL PROGRESS.")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.7))
                Text("Just you, a bot,\nand a little curiosity.")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.white)
                Text("Unranked · No timer · Hints available")
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            .btHeroCard(radius: 20)

            VStack(spacing: 14) {
                infoRow("Topic", topicName)
                infoRow("Practice length", "\(totalQuestions) questions")
                infoRow("Difficulty", "Levels \(engine.floor.rawValue)–\(engine.ceiling.rawValue)")
                infoRow("Opponent", "Practice bot")
            }
            .practiceCard(Color.btSurface)

            Text("The bot is clearly labeled and practice never changes your season points. Your ceiling remains Level \(engine.ceiling.rawValue).")
                .font(.footnote)
                .foregroundStyle(Color.btTextMuted)

            Button("Start bot practice") { startMatch(guided: false) }
                .buttonStyle(BPPrimaryButtonStyle())
            Button("Change topic") { showTopicAlert = true }
                .buttonStyle(BPSecondaryButtonStyle())
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Color.btTextDark)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundStyle(Color.btPrimary)
        }
    }

    // MARK: - 02 Bot question / 03-04 Guided question
    private var questionScreen: some View {
        VStack(alignment: .leading, spacing: 14) {
            if guided {
                PracticeHeader(leadingSystemImage: "chevron.left",
                               leadingAction: { requestLeave(toSetup: true) },
                               trailingTitle: "Exit",
                               trailingAction: { requestLeave(toSetup: true) })
            } else {
                PracticeHeader(leadingSystemImage: "sparkles",   // opens the AI Coach
                               leadingAction: onShowCoach,
                               trailingTitle: "Close",
                               trailingAction: { requestLeave(toSetup: false) })
            }

            if guided {
                Text("Take your time")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.btTextDark)
                    .padding(.top, 12)
                Text("AI Practice Match · Question \(index + 1) of \(totalQuestions)")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)
                PracticeTagChip(text: levelChipText)
                PracticeProgressBar(fraction: Double(index + 1) / Double(totalQuestions))
                Text(question.text)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.btTextDark)
                    .padding(.vertical, 4)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    PracticeTag(text: "BOT PRACTICE · \(index + 1) OF \(totalQuestions)")
                    Text("Think it through.")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(Color.btTextDark)
                    Text("\(subject.rawValue) · Level \(question.difficulty.rawValue) · Unranked")
                        .font(.subheadline)
                        .foregroundStyle(Color.btTextMuted)
                }
                .padding(.top, 12)

                VStack(spacing: 10) {
                    HStack {
                        Text("You").foregroundStyle(Color.btTextDark)
                        Spacer()
                        Text("\(correctCount) correct").foregroundStyle(Color.btPrimary)
                    }
                    HStack {
                        Text("Practice bot").foregroundStyle(Color.btTextDark)
                        Spacer()
                        Text("\(botCorrect) correct").foregroundStyle(Color.btPrimary)
                    }
                }
                .accessibilityElement(children: .combine)
                .font(.footnote)
                .practiceCard(Color.btMint.opacity(0.7))

                Text(question.text)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.btTextDark)
                    .practiceCard(Color.btSurface, radius: 18)
            }

            // Guided practice shows the hint card; the normal match opens the coach sheet
            if guided && hintStep > 0 { hintCard }

            ForEach(question.options.indices, id: \.self) { i in
                Button {
                    selected = i
                } label: {
                    PracticeOptionCard(letter: letter(i),
                                       text: question.options[i],
                                       look: selected == i ? .selected : .normal)
                }
                .buttonStyle(.plain)
            }

            Button(guided ? "Check my reasoning" : "Check answer") { checkAnswer() }
                .buttonStyle(BPPrimaryButtonStyle())
                .disabled(selected == nil)
                .opacity(selected == nil ? 0.5 : 1)

            if !guided {
                Button("Ask AI Coach for a hint") {
                    if hintStep == 0 {          // count a hint once per question
                        hintStep = 1
                        hintsUsed += 1
                    }
                    showCoachSheet = true
                }
                .buttonStyle(BPSecondaryButtonStyle())
            }
        }
        .task(id: question.id) {
            if guided && stage == .question { await askHint() }
        }
    }

    private var hintCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "sparkles")
                .foregroundStyle(Color.bpLavenderText)
                .frame(width: 32, height: 32)
                .background(Color.btSurface.opacity(0.8))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 6) {
                Text("Guided hint · \(max(hintStep, 1)) of 2")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                Text("Start with the rule. Then apply it to the named example.")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
                Text(loadingHint ? "Thinking…" : currentHint)
                    .font(.caption.italic())
                    .foregroundStyle(Color.btTextDark)
                if hintStep == 1 && question.secondHint != nil && !loadingHint {
                    Button("Show hint 2 of 2") {
                        hintStep = 2
                        hintsUsed += 1
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                }
            }
            Spacer(minLength: 0)
        }
        .practiceCard(Color.bpLavender)
    }

    private var currentHint: String {
        hintStep == 2 ? (question.secondHint ?? question.hint) : (hintText ?? question.hint)
    }

    // MARK: - 04 Feedback (correct answer) and the incorrect branch
    private var feedbackScreen: some View {
        let chosen = selected ?? 0
        let correct = chosen == question.correctIndex
        return VStack(alignment: .leading, spacing: 14) {
            PracticeHeader(leadingSystemImage: "chevron.left",
                           leadingAction: { requestLeave(toSetup: true) },
                           trailingTitle: "Exit",
                           trailingAction: { requestLeave(toSetup: true) })

            Text(correct ? (subject == .logic ? "You followed the rule" : "Spot on") : "A useful next step")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.btTextDark)
                .padding(.top, 12)
            Text("\(guided ? "AI Practice Match" : "Bot practice") · Question \(index + 1) of \(totalQuestions)")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
            PracticeTagChip(text: levelChipText)
            PracticeProgressBar(fraction: Double(index + 1) / Double(totalQuestions))

            Text(question.text)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.btTextDark)
                .padding(.vertical, 4)

            PracticeOptionCard(letter: letter(chosen),
                               text: question.options[chosen],
                               look: correct ? .correct : .wrong)

            if correct {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "checkmark.circle")
                        .font(.title3)
                        .foregroundStyle(Color.btPrimary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("That’s sound reasoning")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text(question.explanation)
                            .font(.footnote)
                            .foregroundStyle(Color.btTextMuted)
                    }
                }
                .practiceCard(Color.btMint.opacity(0.7), radius: 16)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(question.trapTitle ?? "Not quite — look again at the rule")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.bpRoseText)
                    Text(question.trapText ?? question.explanation)
                        .font(.footnote)
                        .foregroundStyle(Color.btTextDark)
                }
                .practiceCard(Color.bpRose)

                PracticeOptionCard(letter: letter(question.correctIndex),
                                   text: question.options[question.correctIndex],
                                   look: .correct)

                Text(question.explanation)
                    .font(.footnote)
                    .foregroundStyle(Color.btTextMuted)
            }

            whyOthersCard

            ReportQuestionButton {
                reportTarget = ReportTarget(question: ReviewQuestion(question),
                                            subject: subject.rawValue,   // the subject being practised
                                            level: question.difficulty.rawValue,
                                            source: "Practice")
            }

            Button(index + 1 >= totalQuestions ? "Finish" : "Next question") { nextStep() }
                .buttonStyle(BPPrimaryButtonStyle())
        }
    }

    @ViewBuilder
    private var whyOthersCard: some View {
        let notes = otherNotes
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Why the other answers don’t follow")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                ForEach(notes) { note in
                    Text("\(note.id) · \(note.text)")
                        .font(.footnote)
                        .foregroundStyle(Color.btTextDark)
                }
            }
            .practiceCard(Color.btSurface, radius: 18)
        }
    }

    private var otherNotes: [OtherNote] {
        guard let all = question.whyNot else { return [] }
        return question.options.indices.compactMap { i in
            guard i != question.correctIndex, i < all.count, !all[i].isEmpty else { return nil }
            return OtherNote(id: letter(i), text: all[i])
        }
    }

    // MARK: - 06 Practice complete
    private var completeScreen: some View {
        let rows = skillRows
        return VStack(alignment: .leading, spacing: 14) {
            PracticeHeader(leadingSystemImage: "chevron.left",
                           leadingAction: leaveSession,
                           trailingTitle: "Done",
                           trailingAction: leaveSession)

            Text("There’s your spark")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.btTextDark)
                .padding(.top, 12)
            Text("\(guided ? "AI Practice Match" : "Bot practice") · \(answers.count) of \(totalQuestions) complete")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)

            VStack(spacing: 8) {
                Image(systemName: "leaf")
                    .font(.title2)
                    .foregroundStyle(Color.btPrimary)
                Text("\(answers.count) ideas. Clearer thinking.")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.btTextDark)
                    .multilineTextAlignment(.center)
                Text("\(correctCount) of \(answers.count) correct, with \(hintsUsed) \(hintsUsed == 1 ? "guided hint" : "guided hints").")
                    .font(.footnote)
                    .foregroundStyle(Color.btTextDark)
                Text(botLine)
                    .font(.footnote)
                    .foregroundStyle(Color.btTextMuted)
                PracticeTagChip(text: "UNRANKED · NO RANKING CHANGE")
            }
            .frame(maxWidth: .infinity)
            .practiceCard(Color.btMint, radius: 20)

            VStack(alignment: .leading, spacing: 14) {
                Text("Your reasoning, strengthened")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                ForEach(rows.indices, id: \.self) { i in
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Color.btPrimary)
                            .frame(width: 30, height: 30)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.btPrimary.opacity(0.5), lineWidth: 1)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rows[i].title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.btTextDark)
                            Text(rows[i].detail)
                                .font(.caption)
                                .foregroundStyle(Color.btTextMuted)
                        }
                    }
                }
            }
            .practiceCard(Color.btSurface, radius: 18)

            if let first = answers.first {
                VStack(alignment: .leading, spacing: 6) {
                    Text(first.correct ? "Why your first answer worked" : "Rethinking your first answer")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btTextDark)
                    Text(first.question.explanation)
                        .font(.footnote)
                        .foregroundStyle(Color.btTextDark)
                }
                .practiceCard(Color.bpLavender, radius: 18)
            }

            if !guided && progress.shouldRecommend {
                PracticeInfoCard(
                    title: "A useful next step",
                    text: "These matches felt tough. Try guided AI practice: a hint is shown for every question, with no ranking and no pressure."
                )
                Button("Start guided AI practice") { startMatch(guided: true) }
                    .buttonStyle(BPPrimaryButtonStyle())
            }

            Button("Open AI Coach") { onShowCoach() }
                .buttonStyle(BPSecondaryButtonStyle())
            Button("Ready for multiplayer") { dismiss() }
                .buttonStyle(BPPrimaryButtonStyle())
            Button("Keep practicing") { startMatch(guided: guided) }
                .buttonStyle(BPSecondaryButtonStyle())
        }
    }

    /// e.g. "The practice bot got 3 of 5 · You finished ahead"
    private var botLine: String {
        let result = correctCount > botCorrect ? "You finished ahead"
            : correctCount == botCorrect ? "Level with the bot" : "The bot edged it this time"
        return "The practice bot got \(botCorrect) of \(botAnswers.count) · \(result)"
    }

    private var correctCount: Int {
        answers.filter { $0.correct }.count
    }

    private var skillRows: [(title: String, detail: String)] {
        var order: [String] = []
        var stats: [String: (right: Int, total: Int)] = [:]
        for answer in answers {
            let skill = answer.question.skill ?? topicName
            if stats[skill] == nil {
                order.append(skill)
                stats[skill] = (0, 0)
            }
            stats[skill]!.total += 1
            if answer.correct { stats[skill]!.right += 1 }
        }
        return order.prefix(2).map { skill in
            let s = stats[skill]!
            let note = s.right == s.total ? "Strong foundation" : "Worth another look"
            return (title: skill, detail: "\(s.right) / \(s.total) correct · \(note)")
        }
    }

    // MARK: - Helpers
    private var levelChipText: String {
        "UNRANKED · NO TIMER · LEVEL \(question.difficulty.rawValue)"
    }

    private func letter(_ i: Int) -> String {
        i < letters.count ? letters[i] : "?"
    }

    // MARK: - Logic
    private func startMatch(guided: Bool) {
        self.guided = guided
        progress.startMatch()
        index = 0
        usedTexts = []
        answers = []
        botAnswers = []
        selected = nil
        hintStep = 0
        hintText = nil
        loadingHint = false
        hintsUsed = 0
        question = nextQuestion()
        stage = .question
    }

    /// Leaving mid-run loses the answers, so ask first once something was answered.
    private func requestLeave(toSetup: Bool) {
        if answers.isEmpty {
            toSetup ? leaveSession() : dismiss()
        } else {
            leaveGoesToSetup = toSetup
            showLeaveAlert = true
        }
    }

    // MARK: - Questions (built-in + admin-approved, Feature 14)

    /// Subjects with enough approved questions. Logic always has the built-in ones.
    private var practiceSubjects: [QuizSubject] {
        QuizSubject.allCases.filter { $0 == .logic || RoomService.hasQuestions(for: $0) }
    }

    private var topicName: String { subject == .logic ? QuestionBank.topic : subject.rawValue }

    private var topicMessage: String {
        let missing = QuizSubject.allCases.filter { !practiceSubjects.contains($0) }.map(\.rawValue)
        return missing.isEmpty ? "Every subject is ready to practise."
            : "\(missing.joined(separator: ", ")) will open once an admin approves enough questions."
    }

    /// A question at the engine's current level that hasn't been asked this run;
    /// if none is left at that level, the nearest level.
    private func nextQuestion() -> Question {
        let target = engine.current.rawValue
        let candidates = pool.questions(for: subject).filter { !usedTexts.contains($0.text) }
        let pick = candidates.filter { $0.level == target }.randomElement()
            ?? candidates.shuffled().min { abs($0.level - target) < abs($1.level - target) }
        // Every question in this subject has been asked: allow repeats rather than switching subject.
        guard let pick = pick ?? pool.questions(for: subject).randomElement() else {
            return QuestionBank.next(for: engine.current)
        }
        // A built-in question keeps its skill, second hint and "why not" notes for the Coach,
        // unless an admin has fixed it (then the fixed text is used as it is).
        if let full = QuestionBank.builtIn(key: pick.key), full.text == pick.text {
            return full
        }
        return Question(text: pick.text, options: pick.options, correctIndex: pick.correctIndex,
                        explanation: pick.explanation, hint: pick.hint,
                        difficulty: Difficulty(rawValue: pick.level) ?? engine.current)
    }

    private func leaveSession() {
        guided = false
        selected = nil
        stage = .setup
    }

    private func askHint() async {
        guard hintStep == 0 else { return }
        hintStep = 1
        hintsUsed += 1
        loadingHint = true
        let q = question
        let text = await HintService.hint(for: q)
        if q.id == question.id {            // ignore late replies for an old question
            hintText = text
            loadingHint = false
        }
    }

    private func checkAnswer() {
        guard let chosen = selected else { return }
        let correct = chosen == question.correctIndex
        answers.append(AnswerRecord(question: question, chosen: chosen, correct: correct))
        botAnswers.append(BotPlayer.answersCorrectly(at: question.difficulty))
        if !correct { progress.addMissed(question, chosen: chosen, number: index + 1) }
        engine.record(correct: correct)
        GameEffects.answer(correct: correct)   // A6
        stage = .feedback
    }

    private func nextStep() {
        if index + 1 >= totalQuestions {
            progress.recordMatch(correct: correctCount,
                                 total: answers.count,
                                 level: engine.current,
                                 guided: guided)
            // Integration: finished rounds count towards level, streak and mastery.
            // Practice is unranked (no season points) and has no winner.
            PlayerStore.shared.record(MatchRecord(id: UUID(),
                                                  date: Date(),
                                                  subject: subject,
                                                  mode: .botPractice,
                                                  difficultyLevel: engine.current.rawValue,
                                                  questionsCorrect: correctCount,
                                                  questionsTotal: answers.count,
                                                  won: false))
            stage = .complete
        } else {
            usedTexts.insert(question.text)
            index += 1
            question = nextQuestion()
            selected = nil
            hintStep = 0
            hintText = nil
            loadingHint = false
            stage = .question
        }
    }
}

#Preview {
    PracticeFlowView()
}
