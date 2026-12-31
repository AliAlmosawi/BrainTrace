//
//  CreateRoomView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: 04 · Create quiz room · 01 / Configure room
struct CreateRoomView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthService.self) private var auth
    @Environment(PlayerStore.self) private var player

    /// `true` only when presented modally; as a tab root or pushed screen Back is enough.
    var showsCancel = false
    /// Set by the Quiz Creator's "Use in a room" (Feature 12): the room plays this quiz.
    var quiz: QuizDraft? = nil

    /// Questions the AI just wrote for this room (Feature 6).
    @State private var aiQuiz: QuizDraft?
    /// What the room plays instead of the game's own questions, if anything.
    private var roomQuiz: QuizDraft? { quiz ?? aiQuiz }

    @State private var subject: QuizSubject = .logic
    @State private var questionCount = 5
    @State private var capacity = 4
    @State private var ceilingLevel: Double = 4
    @State private var inviteOnly = true

    // Creating the room in Firestore, then opening its lobby
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var openRoom: RoomEntry?
    @State private var aiStudio: AIStudioStart?
    /// How AI Studio opens: on the room's subject, or on "Others".
    private enum AIStudioStart: String, Identifiable {
        case subject, others
        var id: String { rawValue }
    }
    @State private var subjectSettings = SubjectSettings.shared

    private let capacities = [2, 3, 4, 8, 16]

    /// "9 questions available" for the chosen subject (built-in + approved).
    private var subjectSubtitle: String {
        let count = RoomService.maxQuestions(for: subject)
        return "\(count) question\(count == 1 ? "" : "s") available"
    }

    /// The time per question this room will use (a player's own quiz sets its own).
    private var secondsPerQuestion: Int { roomQuiz?.secondsPerQuestion ?? RoomSettings().secondsPerQuestion }

    /// The difficulty ceiling as a word: Easy, Medium, Hard or Expert.
    private var ceilingName: String { Difficulty(rawValue: Int(ceilingLevel))?.title ?? "Expert" }

    /// "About 3 minutes", from the room's time per question.
    private var lengthSubtitle: String {
        let minutes = max(1, (questionCount * secondsPerQuestion + 30) / 60)
        return "About \(minutes) minute\(minutes == 1 ? "" : "s")"
    }

    /// Match lengths this subject's questions can fill (built-in + approved).
    private var lengths: [Int] { [3, 5, 7, 9].filter { $0 <= RoomService.maxQuestions(for: subject) } }
    @State private var questionPool = QuestionPool.shared

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Make room for ideas")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("You’re the host. Set the tone.")
                                .foregroundStyle(Color.btMuted)
                        }

                        // Subject + Match length (two rows in one card)
                        if let quiz = roomQuiz {
                            BTCard {
                                row(icon: "square.and.pencil",
                                    title: quiz.displayTitle,
                                    subtitle: (aiQuiz == nil ? "Your quiz" : "Made with AI") + " · \(quiz.subject) · \(quiz.levelName) · Unranked",
                                    trailing: "\(RoomService.quizQuestions(quiz).count) questions")
                            }
                            if aiQuiz != nil {
                                Button("Use the game's questions instead") { aiQuiz = nil }
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.btPrimary)
                            }
                        } else {
                        BTCard {
                            VStack(spacing: 14) {
                                Menu {
                                    ForEach(QuizSubject.allCases) { option in
                                        Button(subjectLabel(option)) {
                                            subject = option
                                        }
                                        .disabled(!canPick(option))
                                    }
                                    // The game has no questions of its own for other topics.
                                    Button("Others · the AI writes the questions") {
                                        aiStudio = .others
                                    }
                                } label: {
                                    row(icon: "puzzlepiece",
                                        title: "Subject",
                                        subtitle: subjectSubtitle,
                                        trailing: subject.rawValue)
                                }
                                Divider().background(Color.btPrimary.opacity(0.1))
                                Menu {
                                    ForEach(lengths, id: \.self) { count in
                                        Button("\(count) questions") { questionCount = count }
                                    }
                                } label: {
                                    row(icon: "checklist",
                                        title: "Match length",
                                        subtitle: lengthSubtitle,
                                        trailing: "\(questionCount) questions")
                                }
                            }
                        }
                        }

                        // Room size tiles
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Room size")
                                .font(.title3).bold()
                                .foregroundStyle(Color.btInk)
                            HStack(spacing: 8) {
                                ForEach(capacities, id: \.self) { size in
                                    capacityTile(size)
                                }
                            }
                            Text("Minimum 2 · Best with 2–4 · Scale up to 16")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }

                        // Difficulty ceiling card (a player's own quiz keeps its own level)
                        if roomQuiz == nil {
                        BTCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Difficulty ceiling").bold()
                                        .foregroundStyle(Color.btInk)
                                    Spacer()
                                    Text(ceilingName)
                                        .bold()
                                        .foregroundStyle(Color.btPrimary)
                                }
                                Slider(value: $ceilingLevel, in: 1...4, step: 1)
                                    .tint(Color.btPrimary)
                                HStack {
                                    Text("Easy")
                                    Spacer()
                                    Text("Expert")
                                }
                                .font(.caption)
                                .foregroundStyle(Color.btMuted)
                                Text("Questions stay at or below \(ceilingName) where possible.")
                                    .font(.caption)
                                    .foregroundStyle(Color.btMuted)
                            }
                        }
                        }

                        // Invite only
                        BTCard {
                            Toggle(isOn: aiQuiz == nil ? $inviteOnly : .constant(true)) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Invite only").bold()
                                        .foregroundStyle(Color.btInk)
                                    Text(aiQuiz != nil
                                         ? "Rooms with AI questions are always invite only."
                                         : inviteOnly
                                         ? "Only people with your code can join, for 5 minutes."
                                         : "Quick play players can join too, for 5 minutes.")
                                        .font(.footnote)
                                        .foregroundStyle(Color.btMuted)
                                }
                            }
                            .tint(Color.btPrimary)
                            .disabled(aiQuiz != nil)
                        }

                        Text("\(secondsPerQuestion) seconds per question · Hints cost no points")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)

                    }
                    .btReadableWidth()
                    .padding()
                }

                VStack(spacing: 12) {
                    // Shown above the buttons so it's always visible, not hidden below the scroll area.
                    if let errorMessage {
                        BTErrorText(message: errorMessage)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        createRoom()
                    } label: {
                        if isCreating {
                            ProgressView().tint(.btActionInk)
                        } else {
                            Text("Create room")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(isCreating)

                    // Opens the AI Question Generator (Feature 6 · Huzaifa). Its questions are played in this room only.
                    if roomQuiz == nil {
                        Button {
                            aiStudio = .subject
                        } label: {
                            Label("Generate with AI", systemImage: "sparkles")
                        }
                        .buttonStyle(BTSecondaryButtonStyle())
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
            if showsCancel {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Color.btPrimary)
                }
            }
        }
        .sheet(item: $aiStudio) { start in
            NavigationStack {
                AIStudioView(subject: subject, others: start == .others) { aiQuiz = $0 }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { aiStudio = nil }
                        }
                    }
            }
        }
        .task {
            subjectSettings.startListening()
            questionPool.startListening()      // approved questions unlock subjects live
        }
        // Never start on a subject an admin has closed: move to the first open one.
        .onChange(of: subjectSettings.closed, initial: true) {
            if !canPick(subject), let open = QuizSubject.allCases.first(where: canPick) { subject = open }
        }
        // Keep the match length valid when the subject has fewer questions.
        .onChange(of: lengths) {
            if !lengths.contains(questionCount), let longest = lengths.last { questionCount = longest }
        }
        .fullScreenCover(item: $openRoom, onDismiss: { dismiss() }) { entry in
            if let uid = auth.user?.uid {
                RoomFlowView(code: entry.code, userID: uid)
            }
        }
    }

    // Admins can close a subject for new rooms (Feature 15 · Mujtaba).
    private func canPick(_ option: QuizSubject) -> Bool {
        RoomService.hasQuestions(for: option) && subjectSettings.isOpen(option)
    }

    private func subjectLabel(_ option: QuizSubject) -> String {
        if !RoomService.hasQuestions(for: option) { return "\(option.rawValue) · not enough questions" }
        if !subjectSettings.isOpen(option) { return "\(option.rawValue) · closed by an admin" }
        return option.rawValue
    }

    /// Saves the room in Firestore with a new invite code, then opens its lobby.
    private func createRoom() {
        guard let uid = auth.user?.uid else {
            errorMessage = RoomError.notSignedIn.localizedDescription
            return
        }
        let chosenSubject = roomQuiz?.quizSubject ?? subject
        let customSubject = roomQuiz.flatMap { $0.isCustomSubject ? $0.subject.trimmingCharacters(in: .whitespacesAndNewlines) : nil }
        guard customSubject != nil || subjectSettings.isOpen(chosenSubject) else {
            errorMessage = "\(chosenSubject.rawValue) is closed by an admin right now. Pick another subject."
            return
        }
        errorMessage = nil
        isCreating = true
        var settings = RoomSettings()
        settings.subject = chosenSubject
        settings.customSubject = customSubject
        settings.questionCount = questionCount
        if let quiz = roomQuiz {
            settings.quiz = quiz
            settings.quizIsFromAI = aiQuiz != nil
            settings.secondsPerQuestion = quiz.secondsPerQuestion
            settings.questionCount = RoomService.quizQuestions(quiz).count
        }
        settings.capacity = capacity
        settings.ceiling = Int(ceilingLevel)
        // Quick play strangers only get questions an admin has checked.
        settings.inviteOnly = aiQuiz != nil || inviteOnly
        Task {
            defer { isCreating = false }
            do {
                let code = try await RoomService.create(settings, hostID: uid,
                                                        name: player.displayName,
                                                        avatar: player.settings.avatar)
                openRoom = RoomEntry(code: code)
            } catch {
                errorMessage = RoomError(error).localizedDescription
            }
        }
    }

    private func row(icon: String, title: String, subtitle: String, trailing: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.btPrimary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                    .foregroundStyle(Color.btInk)
                Text(subtitle).font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            Spacer()
            Text(trailing).bold()
                .foregroundStyle(Color.btPrimary)
        }
    }

    private func capacityTile(_ size: Int) -> some View {
        let isOn = capacity == size
        return Button {
            capacity = size
        } label: {
            Text("\(size)")
                .font(.headline)
                .foregroundStyle(isOn ? Color.btOnPrimary : Color.btInk)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isOn ? Color.btPrimary : Color.btSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isOn ? Color.clear : Color.btPrimary.opacity(0.15),
                                lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { CreateRoomView() }
        .previewEnvironment()
}
