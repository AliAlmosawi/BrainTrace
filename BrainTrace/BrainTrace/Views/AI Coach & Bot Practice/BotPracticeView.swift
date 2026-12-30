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

    /// Feature 7: 5 questions give the skill score room to move within a round.
    private let totalQuestions = 5
    /// At most this many missed questions come back in one round, so new ones still appear.
    private let maxReviewsPerRound = 2
    private let letters = ["A", "B", "C", "D"]
    private let learning = LearningStore.shared

    @Environment(\.dismiss) private var dismiss

    @ObservedObject var engine: AdaptiveDifficultyEngine
    @ObservedObject var progress: PracticeProgress
    var onShowCoach: () -> Void

    @State private var stage: Stage
    @State private var guided: Bool
    @State private var index = 0
    @State private var question: Question
    /// The question's key in the shared pool (Feature 14), used for its memory (Feature 7).
    @State private var questionKey = ""
    /// true when this question is a missed one coming back for review.
    @State private var isReview = false
    @State private var reviewsThisRun = 0
    /// When the question appeared, to tell a quick answer from a slow one.
    @State private var questionShownAt = Date()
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
            .btReadableWidth()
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
        // Feature 7: each subject keeps its own skill score.
        .onChange(of: subject) {
            engine.select(subject)
        }
        .alert("Leave this practice?", isPresented: $showLeaveAlert) {
            Button("Leave", role: .destructive) { leaveGoesToSetup ? leaveSession() : dismiss() }
            Button("Keep practicing", role: .cancel) {}
        } message: {
            Text("This run won't be added to your match history.")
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
                    .btFont(size: 32, weight: .semibold)
                    .foregroundStyle(Color.btTextDark)
                Text("Build confidence before your next multiplayer match.")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)
            }
            .padding(.top, 12)

            VStack(alignment: .leading, spacing: 10) {
                Text("LOW PRESSURE. REAL PROGRESS.")
                    .btFont(size: 10, weight: .semibold)
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.7))
                Text("Just you, a bot,\nand a little curiosity.")
                    .btFont(size: 24, weight: .semibold)
                    .foregroundStyle(Color.white)
                Text("Unranked · No timer · Hints available")
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            .btHeroCard(radius: 20)

            VStack(spacing: 14) {
                infoRow("Topic", topicName)
                infoRow("Practice length", "\(totalQuestions) questions")
                infoRow("Your limits", "Levels \(engine.floor.rawValue)–\(engine.ceiling.rawValue)")
                infoRow("Opponent", "Practice bot")
                SkillMeter(engine: engine)      // Feature 7: where this subject starts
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
                    .btFont(size: 30, weight: .semibold)
                    .foregroundStyle(Color.btTextDark)
                    .padding(.top, 12)
                Text("Guided practice · Question \(index + 1) of \(totalQuestions)")
                    .font(.subheadline)
                    .foregroundStyle(Color.btTextMuted)
                PracticeTagChip(text: levelChipText)
                PracticeProgressBar(fraction: Double(index + 1) / Double(totalQuestions))
                SkillMeter(engine: engine, compact: true)
                if isReview { reviewTag }
                Text(question.text)
                    .btFont(size: 20, weight: .medium)
                    .foregroundStyle(Color.btTextDark)
                    .padding(.vertical, 4)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    PracticeTag(text: "BOT PRACTICE · \(index + 1) OF \(totalQuestions)")
                    Text("Think it through.")
                        .btFont(size: 32, weight: .semibold)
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

                SkillMeter(engine: engine, compact: true)
                if isReview { reviewTag }

                Text(question.text)
                    .btFont(size: 18, weight: .medium)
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

    /// Feature 7: marks a missed question coming back for review.
    private var reviewTag: some View {
        Label("Review · you missed this one before", systemImage: "arrow.counterclockwise")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.bpLavenderText)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.bpLavender, in: Capsule())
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
                .btFont(size: 30, weight: .semibold)
                .foregroundStyle(Color.btTextDark)
                .padding(.top, 12)
            Text("\(guided ? "Guided practice" : "Practice") · Question \(index + 1) of \(totalQuestions)")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
            PracticeTagChip(text: levelChipText)
            PracticeProgressBar(fraction: Double(index + 1) / Double(totalQuestions))

            Text(question.text)
                .btFont(size: 20, weight: .medium)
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

            // Feature 7: how the answer moved the skill score, and any level change.
            if let change = engine.lastChange {
                LevelChangeBanner(change: change)
            }
            skillChangeLine(correct: correct)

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

    /// "+9 skill · 38 · Medium", plus a note when a review was answered.
    private func skillChangeLine(correct: Bool) -> some View {
        let delta = Int(engine.lastDelta.rounded())
        let sign = delta > 0 ? "+" : ""
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(sign)\(delta) \(engine.subject.rawValue) skill · now \(Int(engine.rating.rounded())) (\(engine.current.title))")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(delta >= 0 ? Color.btPrimary : Color.bpRoseText)
            if isReview {
                Text(correct ? "Learned! This one won't come back unless you miss it again."
                             : "This one will come back again in a couple of rounds.")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
            } else if !correct {
                Text("It will come back in a couple of rounds so you can try it again.")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
            }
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
                .btFont(size: 30, weight: .semibold)
                .foregroundStyle(Color.btTextDark)
                .padding(.top, 12)
            Text("\(guided ? "Guided practice" : "Practice") · \(answers.count) of \(totalQuestions) complete")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)

            VStack(spacing: 8) {
                Image(systemName: "leaf")
                    .font(.title2)
                    .foregroundStyle(Color.btPrimary)
                Text("\(answers.count) ideas. Clearer thinking.")
                    .btFont(size: 24, weight: .semibold)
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

            // Feature 7: where the round left the skill score, and the next step.
            VStack(alignment: .leading, spacing: 12) {
                SkillMeter(engine: engine)
                if let step = nextStepCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(step.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text(step.text)
                            .font(.footnote)
                            .foregroundStyle(Color.btTextMuted)
                    }
                    .accessibilityElement(children: .combine)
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
        engine.select(subject)          // Feature 7: this subject's own skill score
        learning.startRound()           // reviews are scheduled in rounds
        index = 0
        usedTexts = []
        reviewsThisRun = 0
        answers = []
        botAnswers = []
        selected = nil
        hintStep = 0
        hintText = nil
        loadingHint = false
        hintsUsed = 0
        question = nextQuestion()
        questionShownAt = Date()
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

    /// Feature 7 · smart repeats. Picks the next question for the engine's current level,
    /// never one already asked this run, in this order:
    ///   1. a question you missed before whose review round has come (up to 2 a round,
    ///      within one level of yours), so mistakes come back until they're learned
    ///   2. a question you've never seen, at your level
    ///   3. a question you've never seen, one level away
    ///   4. one you already answered right, the longest ago first, at your level
    ///   5. anything left in the subject, nearest level and longest ago first
    private func nextQuestion() -> Question {
        let target = engine.current.rawValue
        let all = pool.questions(for: subject)
        let fresh = all.filter { !usedTexts.contains($0.text) }
        let seenLongAgo: (PooledQuestion, PooledQuestion) -> Bool = {
            (learning.memory(for: $0.key)?.lastRound ?? 0) < (learning.memory(for: $1.key)?.lastRound ?? 0)
        }

        var pick: PooledQuestion?
        isReview = false
        if reviewsThisRun < maxReviewsPerRound,
           let review = fresh.filter({ learning.isDue($0.key) && abs($0.level - target) <= 1 }).randomElement() {
            pick = review
            isReview = true
            reviewsThisRun += 1
        }
        let unseen: [PooledQuestion] = fresh.filter { learning.memory(for: $0.key) == nil }
        if pick == nil {
            pick = unseen.filter { $0.level == target }.randomElement()
        }
        if pick == nil {
            pick = unseen.filter { abs($0.level - target) == 1 }.randomElement()
        }
        if pick == nil {
            let known: [PooledQuestion] = fresh.filter { question in
                question.level == target && (learning.memory(for: question.key)?.isKnown ?? false)
            }
            pick = known.sorted(by: seenLongAgo).first
        }
        if pick == nil {
            let nearest: [PooledQuestion] = fresh.sorted { a, b in
                let da = abs(a.level - target)
                let db = abs(b.level - target)
                return da != db ? da < db : seenLongAgo(a, b)
            }
            pick = nearest.first
        }
        if pick == nil {
            pick = all.randomElement()      // everything was asked this run: allow repeats
        }

        guard let pick else {
            questionKey = ""
            return QuestionBank.next(for: engine.current)
        }
        questionKey = pick.key
        // A built-in question keeps its skill, second hint and "why not" notes for the Coach,
        // unless an admin has fixed it (then the fixed text is used as it is).
        if let full = QuestionBank.builtIn(key: pick.key), full.text == pick.text {
            return full
        }
        return Question(text: pick.text, options: pick.options, correctIndex: pick.correctIndex,
                        explanation: pick.explanation, hint: pick.hint,
                        difficulty: Difficulty(rawValue: pick.level) ?? engine.current)
    }

    // MARK: - Where the player stands (Feature 7)

    /// Questions in this subject at a level.
    private func questions(at level: Difficulty) -> [PooledQuestion] {
        pool.questions(for: subject).filter { $0.level == level.rawValue }
    }

    /// Never-seen questions left at a level.
    private func unseenCount(at level: Difficulty) -> Int {
        questions(at: level).filter { learning.memory(for: $0.key) == nil }.count
    }

    /// Missed questions in this subject still waiting to come back.
    private var pendingReviews: Int {
        pool.questions(for: subject).filter { learning.memory(for: $0.key)?.dueRound != nil }.count
    }

    /// Every question at the level answered right, with no reviews waiting.
    private func hasCleared(_ level: Difficulty) -> Bool {
        let list = questions(at: level)
        return !list.isEmpty && list.allSatisfy { learning.memory(for: $0.key)?.isKnown ?? false }
    }

    /// The subject with the lowest skill score (not practised counts as lowest).
    private var weakestOtherSubject: QuizSubject? {
        QuizSubject.allCases.filter { $0 != subject && practiceSubjects.contains($0) }
            .min { (learning.skill(for: $0)?.rating ?? -1) < (learning.skill(for: $1)?.rating ?? -1) }
    }

    /// The next step for the player, shown when a round ends.
    private var nextStepCard: (title: String, text: String)? {
        let level = engine.current
        let next = Difficulty(rawValue: level.rawValue + 1)
        if hasCleared(level) {
            if let next, level < engine.ceiling {
                return ("\(level.title) \(subject.rawValue) cleared!",
                        "You've answered every \(level.title) \(subject.rawValue) question right. Keep it up and you'll move up to \(next.title).")
            }
            if let next {
                return ("You've mastered \(level.title) \(subject.rawValue)!",
                        "Raise your challenge ceiling in Profile → Edit profile to unlock \(next.title) questions.")
            }
            let other = weakestOtherSubject.map { " Try \($0.rawValue) next, or" } ?? ""
            return ("You've mastered Expert \(subject.rawValue)! 🏆",
                    "\(other) take on real players in Quick play, a room or a tournament.")
        }
        if pendingReviews > 0 {
            return ("Mistakes come back",
                    "\(pendingReviews) \(pendingReviews == 1 ? "question you missed comes" : "questions you missed come") back in your next rounds, until you get \(pendingReviews == 1 ? "it" : "them") right.")
        }
        let left = unseenCount(at: level)
        if left > 0 {
            return ("\(left) new \(level.title) \(left == 1 ? "question" : "questions") to go",
                    "Your skill decides what comes next: answer well and harder questions open up.")
        }
        return nil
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
        // Feature 7: move the skill score (quick answers count a little more, hints a little
        // less) and remember the question so a miss comes back later.
        engine.record(correct: correct,
                      level: question.difficulty,
                      seconds: Date().timeIntervalSince(questionShownAt),
                      hintsUsed: hintStep)
        if !questionKey.isEmpty { learning.remember(questionKey, correct: correct) }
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
            questionShownAt = Date()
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
