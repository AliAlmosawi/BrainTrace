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

    @State private var subject: QuizSubject = .logic
    @State private var questionCount = 5
    @State private var capacity = 4
    @State private var ceilingLevel: Double = 4
    @State private var inviteOnly = true

    // Creating the room in Firestore, then opening its lobby
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var openRoom: RoomEntry?
    @State private var showAIStudio = false
    @State private var subjectSettings = SubjectSettings.shared

    private let capacities = [2, 3, 4, 8, 16]

    /// "9 questions available" for the chosen subject (built-in + approved).
    private var subjectSubtitle: String {
        let count = RoomService.maxQuestions(for: subject)
        return "\(count) question\(count == 1 ? "" : "s") available"
    }

    /// "About 3 minutes" (30 seconds per question).
    private var lengthSubtitle: String {
        let minutes = max(1, (questionCount * 30 + 30) / 60)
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
                        if let quiz {
                            BTCard {
                                row(icon: "square.and.pencil",
                                    title: quiz.displayTitle,
                                    subtitle: "Your quiz · \(quiz.subject) · Level \(quiz.level)",
                                    trailing: "\(RoomService.quizQuestions(quiz).count) questions")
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
                        if quiz == nil {
                        BTCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Difficulty ceiling").bold()
                                        .foregroundStyle(Color.btInk)
                                    Spacer()
                                    Text("Level \(Int(ceilingLevel))")
                                        .bold()
                                        .foregroundStyle(Color.btPrimary)
                                }
                                Slider(value: $ceilingLevel, in: 1...4, step: 1)
                                    .tint(Color.btPrimary)
                                HStack {
                                    Text("Foundation")
                                    Spacer()
                                    Text("Advanced")
                                }
                                .font(.caption)
                                .foregroundStyle(Color.btMuted)
                                Text("Questions stay at or below Level \(Int(ceilingLevel)) where possible.")
                                    .font(.caption)
                                    .foregroundStyle(Color.btMuted)
                            }
                        }
                        }

                        // Invite only
                        BTCard {
                            Toggle(isOn: $inviteOnly) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Invite only").bold()
                                        .foregroundStyle(Color.btInk)
                                    Text("Anyone with your code can join.")
                                        .font(.footnote)
                                        .foregroundStyle(Color.btMuted)
                                }
                            }
                            .tint(Color.btPrimary)
                        }

                        Text("\(quiz?.secondsPerQuestion ?? 30) seconds per question · Hints cost no points")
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
                            ProgressView().tint(.white)
                        } else {
                            Text("Create room")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(isCreating)

                    // Opens the AI Question Generator (Feature 6 · Huzaifa). Its questions go to admin review first.
                    if quiz == nil {
                        Button {
                            showAIStudio = true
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
        .sheet(isPresented: $showAIStudio) {
            NavigationStack {
                AIStudioView(subject: subject)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { showAIStudio = false }
                        }
                    }
            }
        }
        .task {
            subjectSettings.startListening()
            questionPool.startListening()      // approved questions unlock subjects live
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
        if !RoomService.hasQuestions(for: option) { return "\(option.rawValue) · needs AI questions" }
        if !subjectSettings.isOpen(option) { return "\(option.rawValue) · closed by an admin" }
        return option.rawValue
    }

    /// Saves the room in Firestore with a new invite code, then opens its lobby.
    private func createRoom() {
        guard let uid = auth.user?.uid else {
            errorMessage = RoomError.notSignedIn.localizedDescription
            return
        }
        let chosenSubject = quiz?.quizSubject ?? subject
        guard subjectSettings.isOpen(chosenSubject) else {
            errorMessage = "\(chosenSubject.rawValue) is closed by an admin right now. Pick another subject."
            return
        }
        errorMessage = nil
        isCreating = true
        var settings = RoomSettings()
        settings.subject = quiz?.quizSubject ?? subject
        settings.questionCount = questionCount
        if let quiz {
            settings.quiz = quiz
            settings.secondsPerQuestion = quiz.secondsPerQuestion
            settings.questionCount = RoomService.quizQuestions(quiz).count
        }
        settings.capacity = capacity
        settings.ceiling = Int(ceilingLevel)
        settings.inviteOnly = inviteOnly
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
                .foregroundStyle(isOn ? .white : Color.btInk)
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
