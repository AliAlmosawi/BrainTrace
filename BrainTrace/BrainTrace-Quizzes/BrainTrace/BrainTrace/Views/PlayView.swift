//
//  PlayView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//


import SwiftUI
import Combine

enum PlayRoute: Hashable {
    case create, createQuiz, lobby, match, results
}

// MARK: - Shared pieces for the Play screens

struct RoomHeader: View {
    var onBack: (() -> Void)? = nil
    var trailingTitle: String? = nil
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        ZStack {
            HStack(spacing: 6) {
                Image(systemName: "brain.head.profile")
                    .foregroundColor(.btTealText)
                Text("Brain Trace")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btInk)
            }

            HStack {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.btTealText)
                    }
                    .accessibilityLabel("Back")
                }
                Spacer()
                if let trailingTitle, let trailingAction {
                    Button(trailingTitle, action: trailingAction)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.btTealText)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

func quizInitials(_ name: String) -> String {
    name.split(separator: " ").prefix(2).compactMap { $0.first }.map { String($0) }.joined().uppercased()
}

struct QuizAvatar: View {
    let name: String

    var body: some View {
        Text(quizInitials(name))
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.btTealText)
            .frame(width: 36, height: 36)
            .background(Circle().fill(Color.btMintFill))
    }
}

// MARK: - The Play tab

struct PlayView: View {
    @EnvironmentObject private var quiz: QuizStore
    @State private var path: [PlayRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            PlayHomeView(path: $path)
                .navigationDestination(for: PlayRoute.self) { route in
                    switch route {
                    case .create: CreateRoomView(path: $path)
                    case .createQuiz: CreateRoomView(path: $path, startWithOwnQuestions: true)
                    case .lobby: RoomLobbyView(path: $path)
                    case .match: QuizMatchView(path: $path)
                    case .results: QuizResultsView(path: $path)
                    }
                }
        }
        // The room's state decides which screen is on top.
        .onChange(of: quiz.room?.state) { _, newState in
            switch newState {
            case .running:
                if path.contains(.lobby) && !path.contains(.match) { path.append(.match) }
            case .finished:
                if path.contains(.match) && !path.contains(.results) { path.append(.results) }
            case .none:
                path.removeAll()          // the room closed
            default:
                break
            }
        }
    }
}

// MARK: - Play home

enum TopicPurpose: String, Identifiable {
    case quickPlay, practice
    var id: String { rawValue }
}

struct PlayHomeView: View {
    @Binding var path: [PlayRoute]
    @EnvironmentObject private var quiz: QuizStore

    @State private var code = ""
    @State private var topicSheet: TopicPurpose?
    @State private var searching: QuizSubject?
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Better together")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(.btInk)
                            Text("A challenge for every kind of curious.")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 8)

                        practiceCard
                        quickPlayCard
                        roomCard
                        quizCard
                        codeSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 110)
                }
                .scrollDismissesKeyboard(.interactively)
            }

            if let searching {
                searchingOverlay(searching)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $topicSheet) { purpose in
            TopicPickerSheet(purpose: purpose) { subject in
                pick(subject, for: purpose)
            }
            .presentationDetents([.medium])
        }
        .onChange(of: code) {
            let cleaned = QuizStore.cleanCode(code)
            if cleaned != code { code = cleaned }
        }
        .alert(
            "Can't do that yet",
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

    // MARK: Cards

    private var practiceCard: some View {
        Button {
            topicSheet = .practice
        } label: {
            VStack(spacing: 4) {
                Text("Bot practice →")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btInk)
                Text("Solo rounds · Your pace, no pressure")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.btInk)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
        }
        .buttonStyle(.plain)
    }

    private var quickPlayCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "bolt")
                    .font(.system(size: 18))
                    .foregroundColor(.btTealText)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Find your next match")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.btInk)
                    Text("Matched to your level. Usually under 15s.")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
            }

            Button("Quick play") { topicSheet = .quickPlay }
                .buttonStyle(BTButtonStyle())
        }
        .btCard(fill: .btMintFill)
    }

    private var roomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "person.2")
                    .foregroundColor(.btTealText)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.btMintFill))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bring your people")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.btInk)
                    Text("Create a room and share the code.")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
            }

            Button {
                path.append(.create)
            } label: {
                Text("Create a room")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btTealText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.btMintFill))
            }
            .buttonStyle(.plain)
        }
        .btCard()
    }

    private var quizCard: some View {
        Button {
            path.append(.createQuiz)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Create a quiz →")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btTealText)
                Text("Write your own questions")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
            .btCard()
        }
        .buttonStyle(.plain)
    }

    private var codeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("HAVE A ROOM CODE?")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.gray)

            TextField(QuizSimulation.demoCode, text: $code)
                .font(.system(size: 18, weight: .medium, design: .monospaced))
                .foregroundColor(.btInk)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.join)
                .onSubmit(join)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))

            // DEMO: remove with QuizSimulation.swift
            Text("Demo: try the code \(QuizSimulation.demoCode)")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.btPurpleText)

            Button("Join room", action: join)
                .buttonStyle(BTButtonStyle())
                .disabled(code.count < 6)
                .opacity(code.count < 6 ? 0.5 : 1)
        }
    }

    private func searchingOverlay(_ subject: QuizSubject) -> some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                Text("Finding your match...")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btInk)
                Text("\(subject.rawValue) · matched to your level")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
            .padding(28)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
        }
    }

    // MARK: Actions

    private func pick(_ subject: QuizSubject, for purpose: TopicPurpose) {
        topicSheet = nil

        switch purpose {
        case .practice:
            // A short pause lets the sheet finish closing before the screen changes.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                quiz.startPractice(subject: subject)
                path = [.match]
            }
        case .quickPlay:
            searching = subject
            // DEMO: the wait and the rooms are simulated until real rooms exist.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                do {
                    try quiz.quickPlay(subject: subject)
                    path = [.lobby]
                } catch {
                    errorMessage = error.localizedDescription
                }
                searching = nil
            }
        }
    }

    private func join() {
        do {
            try quiz.joinRoom(code: code)
            code = ""
            path = [.lobby]
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Topic picker

struct TopicPickerSheet: View {
    let purpose: TopicPurpose
    let onPick: (QuizSubject) -> Void

    private func details(_ subject: QuizSubject) -> (icon: String, blurb: String) {
        switch subject {
        case .logic: return ("lightbulb", "Reason from facts to what must be true.")
        case .science: return ("leaf", "Evidence, energy, health and the planet.")
        case .other: return ("sparkles", "General knowledge and more.")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(purpose == .quickPlay ? "Pick a topic" : "Practice a topic")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.btInk)
                Text(purpose == .quickPlay ? "We'll find an open room for it." : "Solo rounds, no timer.")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }

            ForEach(QuizSubject.allCases) { subject in
                let info = details(subject)
                row(icon: info.icon, title: subject.rawValue, blurb: info.blurb) {
                    onPick(subject)
                }
            }

            row(icon: "shuffle", title: "Surprise me", blurb: "A random topic.") {
                onPick(QuizSubject.allCases.randomElement() ?? .logic)
            }

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppBackground())
    }

    private func row(icon: String, title: String, blurb: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(.btTealText)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.btMintFill))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.btInk)
                    Text(blurb)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.btTealText)
            }
            .btCard()
        }
        .buttonStyle(.plain)
    }
}
