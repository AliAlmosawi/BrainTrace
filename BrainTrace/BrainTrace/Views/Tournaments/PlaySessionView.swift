//
//  PlaySessionViewswift.swift
//  BrainTrace
//
//  Created by BP-36-201-10 on 12/12/2026.
//

import SwiftUI
import Combine

private let optionLetters = ["A", "B", "C", "D"]

struct PlaySessionView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(PlayerStore.self) private var player
    @Environment(\.dismiss) private var dismiss

    private enum Stage { case lobby, question, feedback, results }

    @State private var stage: Stage?
    @State private var showLeave = false
    @State private var showExit = false

    private var tournament: Tournament? { store.tournament(tournamentID) }
    private var attempt: Attempt { store.attempt(for: tournamentID) }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: back)

                if let t = tournament, let current = stage {
                    content(t, current)
                } else {
                    Spacer()
                }
            }
        }
        .onAppear(perform: setup)
        .announcesNewBadges()      // Feature 10: badges unlocked by finishing the tournament
        .alert("Leave the tournament?", isPresented: $showLeave) {   // centred (dialogs were anchored at the top)
            Button("Leave tournament", role: .destructive) {
                if let t = tournament { store.leave(t) }
                dismiss()
            }
            Button("Stay in tournament", role: .cancel) {}
        } message: {
            Text("You'll give up your place. You can rejoin while places are open.")
        }
        .alert("Exit for now?", isPresented: $showExit) {   // centred (dialogs were anchored at the top)
            Button("Exit", role: .destructive) { dismiss() }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text("Your progress is saved. You can continue until the tournament ends.")
        }
    }

    // MARK: Flow

    /// Decides where to start, so closing and reopening the screen resumes where you were.
    private func setup() {
        guard stage == nil, let t = tournament else { return }
        guard !t.questions.isEmpty else { dismiss(); return }

        if attempt.isFinished || Date() >= t.endsAt {
            stage = .results          // finished, or the tournament is over
        } else if attempt.answers.isEmpty && Date() < t.startsAt {
            stage = .lobby
        } else if let q = currentQuestion(t), attempt.answers[q.id] != nil {
            stage = .feedback
        } else {
            stage = .question
        }
    }

    private func back() {
        switch stage {
        case .question, .feedback: showExit = true
        default: dismiss()
        }
    }

    private func currentQuestion(_ t: Tournament) -> TournamentQuestion? {
        t.questions.indices.contains(attempt.currentIndex) ? t.questions[attempt.currentIndex] : nil
    }

    private func submit(_ choice: Int, _ question: TournamentQuestion) {
        store.submit(choice: choice, for: question, in: tournamentID)
        GameEffects.answer(correct: choice == question.correctIndex)   // A6
        stage = .feedback
    }

    private func next() {
        if store.advance(in: tournamentID), let t = tournament {
            recordFinish(t)
        }
        // The tournament ended while playing: no more questions.
        stage = attempt.isFinished || Date() >= (tournament?.endsAt ?? .distantFuture) ? .results : .question
    }

    /// Integration: a finished tournament goes into the player's real match history,
    /// so it counts towards level, streak, mastery, badges and season points.
    /// `won` stays false: the winner is only known once everyone has played.
    private func recordFinish(_ t: Tournament) {
        // The tournament's id is the match id, so the win can be settled once it ends.
        player.record(MatchRecord(id: t.id,
                                  date: Date(),
                                  subject: t.quizSubject,
                                  mode: .tournament,
                                  difficultyLevel: t.difficultyLevel,
                                  questionsCorrect: attempt.correctCount(in: t.questions),
                                  questionsTotal: t.questions.count,
                                  won: false))
    }

    /// Once the tournament is over, a first place is saved as a win (Feature 4).
    private func settleWin(_ t: Tournament) {
        guard t.currentPhase == .ended, attempt.isFinished, let you = store.results(for: t).you,
              you.rank == 1 else { return }
        let shared = store.results(for: t).standings.filter { $0.rank == 1 }.count > 1
        player.settleTournament(id: t.id, won: true, shared: shared)
    }

    @ViewBuilder
    private func content(_ t: Tournament, _ current: Stage) -> some View {
        switch current {
        case .lobby:
            LobbyStage(tournament: t,
                       others: store.otherPlayers(in: t),
                       onStart: { stage = .question },
                       onLeave: { showLeave = true })
        case .question:
            if let q = currentQuestion(t) {
                QuestionStage(tournament: t, question: q,
                              startedAt: { store.questionStart(for: q.id, in: tournamentID) },
                              number: attempt.currentIndex + 1, total: t.questions.count,
                              onSubmit: { choice in submit(choice, q) },
                              onExit: { showExit = true })
                    .id(q.id)
            }
        case .feedback:
            if let q = currentQuestion(t) {
                FeedbackStage(tournament: t, question: q,
                              number: attempt.currentIndex + 1, total: t.questions.count,
                              choice: attempt.answers[q.id] ?? -1,
                              onContinue: next)
            }
        case .results:
            ResultsStage(tournament: t, results: store.results(for: t), onDone: { dismiss() })
                .onAppear { settleWin(t) }
        }
    }
}

// MARK: - Shared pieces

private struct StageTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .btFont(size: 30, weight: .semibold)
                .foregroundColor(.btInk)
            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.btMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }
}

private struct ProgressTrack: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.btTealText.opacity(0.15))
                Capsule().fill(Color.btButtonGreen)
                    .frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 4)
    }
}

private enum OptionState { case normal, selected, correct, wrong }

private struct OptionRow: View {
    let letter: String
    let text: String
    let state: OptionState

    private var highlighted: Bool { state != .normal }
    private var accent: Color {
        state == .wrong ? Color.btDanger : .btButtonGreen
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(letter)
                .btFont(size: 12, weight: .bold)
                .foregroundColor(highlighted ? .white : .btTealText)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(highlighted ? accent : Color.btMintFill)
                )

            Text(text)
                .btFont(size: 15)
                .foregroundColor(.btInk)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            if state == .correct {
                Image(systemName: "checkmark.circle.fill").foregroundColor(.btButtonGreen)
            }
            if state == .wrong {
                Image(systemName: "xmark.circle.fill").foregroundColor(accent)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.btSurface))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(accent, lineWidth: highlighted ? 2 : 0)
        )
    }
}

private func initials(_ name: String) -> String {
    name.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined().uppercased()
}

private struct Avatar: View {
    let name: String

    var body: some View {
        Text(initials(name))
            .btFont(size: 11, weight: .semibold)
            .foregroundColor(.btTealText)
            .frame(width: 32, height: 32)
            .background(Circle().fill(Color.btMintFill))
    }
}

// MARK: - 1. Lobby

private struct LobbyStage: View {
    let tournament: Tournament
    /// Other accounts that really joined (no made-up names).
    let others: [String]
    let onStart: () -> Void
    let onLeave: () -> Void

    @State private var now = Date()
    @State private var isReady = false
    @State private var started = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var remaining: Int {
        max(0, Int(tournament.startsAt.timeIntervalSince(now).rounded(.up)))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                StageTitle(title: tournament.title,
                           subtitle: "\(tournament.sdg) · \(tournament.scheduleLine)")

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("LOBBY OPEN")
                            .btFont(size: 10, weight: .bold)
                            .foregroundColor(.btTealText)
                        Spacer()
                        Text("\(tournament.participantCount) JOINED")
                            .btFont(size: 10, weight: .bold)
                            .foregroundColor(.btTealText)
                    }
                    Text(clockText(remaining))
                        .font(.system(size: 44, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.btInk)
                    Text("Until the first question · Starts at \(tournament.startTimeText)")
                        .btFont(size: 13)
                        .foregroundColor(.btInk)
                    Text(isReady ? "You're ready. Stay here for the start."
                                 : "Tap the button below when you're set.")
                        .btFont(size: 12)
                        .foregroundColor(.btTealText)
                }
                .btCard(fill: .btMintFill)

                Text("Learning together")
                    .btFont(size: 16, weight: .medium)
                    .foregroundColor(.btInk)

                VStack(spacing: 14) {
                    lobbyRow(name: "You",
                             detail: "Levels \(tournament.minLevel)–\(tournament.maxLevel)",
                             ready: isReady)
                    ForEach(others, id: \.self) { name in
                        lobbyRow(name: name, detail: "Joined", ready: nil)
                    }
                    Text(others.isEmpty ? "No one else has joined yet · Tournament-wide standings"
                                        : "Tournament-wide standings")
                        .btFont(size: 11)
                        .foregroundColor(.btMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .btCard()

                Button {
                    isReady.toggle()
                } label: {
                    Text(isReady ? "✓ You're ready" : "I'm ready")
                }
                .buttonStyle(BTButtonStyle())

                Button("Leave tournament", action: onLeave)
                    .btFont(size: 14, weight: .medium)
                    .foregroundColor(.btTealText)
                    .frame(maxWidth: .infinity)
            }
            .btReadableWidth()
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .onReceive(timer) { date in
            now = date
            if remaining == 0 && !started {
                started = true          // the first question begins automatically
                onStart()
            }
        }
    }

    private func lobbyRow(name: String, detail: String?, ready: Bool?) -> some View {
        HStack(spacing: 12) {
            Avatar(name: name)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .btFont(size: 14, weight: .semibold)
                    .foregroundColor(.btInk)
                if let detail {
                    Text(detail)
                        .btFont(size: 11)
                        .foregroundColor(.btMuted)
                }
            }
            Spacer()
            if let ready {   // only known for you on this device
                Text(ready ? "Ready" : "Not ready")
                    .btFont(size: 13, weight: .medium)
                    .foregroundColor(ready ? .btTealText : .btMuted)
            }
        }
    }
}

// MARK: - 2. Question

private struct QuestionStage: View {
    let tournament: Tournament
    let question: TournamentQuestion
    /// When the question was first shown (saved), so reopening keeps the same deadline.
    let startedAt: () -> Date
    let number: Int
    let total: Int
    let onSubmit: (Int) -> Void
    let onExit: () -> Void

    @State private var selected: Int?
    @State private var deadline = Date()
    @State private var now = Date()
    @State private var submitted = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var remaining: Int {
        max(0, Int(deadline.timeIntervalSince(now).rounded(.up)))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    StageTitle(title: tournament.title, subtitle: "Question \(number) of \(total)")

                    HStack {
                        BadgePill(text: "\(tournament.sdg) · \(tournament.subject) · LEVEL \(tournament.minLevel)".uppercased(),
                                  style: .mint)
                        Spacer()
                        Text(clockText(remaining))
                            .btFont(size: 16, weight: .medium)
                            .monospacedDigit()
                            .foregroundColor(remaining <= 10 ? .btDanger : .btInk)
                    }

                    ProgressTrack(value: Double(number) / Double(total))

                    Text(question.text)
                        .btFont(size: 20, weight: .semibold)
                        .foregroundColor(.btInk)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 10) {
                        ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                            Button {
                                selected = index
                            } label: {
                                OptionRow(letter: optionLetters[index], text: option,
                                          state: selected == index ? .selected : .normal)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .btReadableWidth()
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }

            VStack(spacing: 10) {
                Button("Submit answer") { submit() }
                    .buttonStyle(BTButtonStyle())
                    .disabled(selected == nil)
                    .opacity(selected == nil ? 0.5 : 1)

                Button("Exit safely · Confirm before leaving the tournament", action: onExit)
                    .btFont(size: 11)
                    .foregroundColor(.btMuted)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .onAppear {
            now = Date()
            deadline = startedAt().addingTimeInterval(Double(tournament.secondsPerQuestion))
        }
        .onReceive(timer) { date in
            now = date
            if remaining == 0 { submit() }      // out of time: counts as no answer
        }
    }

    private func submit() {
        guard !submitted else { return }
        submitted = true
        onSubmit(selected ?? -1)
    }
}

// MARK: - 3. Feedback

private struct FeedbackStage: View {
    let tournament: Tournament
    let question: TournamentQuestion
    let number: Int
    let total: Int
    let choice: Int                    // -1 = time ran out
    let onContinue: () -> Void

    private var isCorrect: Bool { choice == question.correctIndex }

    private var headline: String {
        if isCorrect { return "A well-supported answer" }
        return choice == -1 ? "Time ran out" : "Not quite"
    }

    private var buttonTitle: String {
        if number >= total { return "Finish tournament" }
        return number == total - 1 ? "Continue to final round" : "Next question"
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    StageTitle(title: headline,
                               subtitle: "\(tournament.title) · Question \(number) of \(total)")

                    Text(question.text)
                        .btFont(size: 18, weight: .semibold)
                        .foregroundColor(.btInk)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 10) {
                        ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                            OptionRow(letter: optionLetters[index], text: option, state: state(for: index))
                        }
                    }

                    if !question.explanation.isEmpty {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "checkmark.circle")
                                .foregroundColor(.btTealText)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(question.explanationTitle.isEmpty ? "Why this is right" : question.explanationTitle)
                                    .btFont(size: 14, weight: .semibold)
                                    .foregroundColor(.btInk)
                                Text(question.explanation)
                                    .btFont(size: 12)
                                    .foregroundColor(.btMuted)
                            }
                        }
                        .btCard(fill: .btMintFill)
                    }

                    if !question.tip.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(question.tipTitle.isEmpty ? "Worth remembering" : question.tipTitle)
                                .btFont(size: 14, weight: .semibold)
                                .foregroundColor(.btInk)
                            Text(question.tip)
                                .btFont(size: 12)
                                .foregroundColor(.btMuted)
                        }
                        .btCard()
                    }
                }
                .btReadableWidth()
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }

            Button(buttonTitle, action: onContinue)
                .buttonStyle(BTButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
        }
    }

    private func state(for index: Int) -> OptionState {
        if index == question.correctIndex { return .correct }
        if index == choice { return .wrong }
        return .normal
    }
}

// MARK: - 4. Results

private struct ResultsStage: View {
    let tournament: Tournament
    let results: TournamentResults
    let onDone: () -> Void

    private var you: Standing? { results.you }
    private var isFinal: Bool { tournament.currentPhase == .ended }

    private var rows: [Standing] {
        var top = Array(results.standings.prefix(3))
        if let you, !top.contains(where: { $0.id == you.id }) { top.append(you) }
        return top
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    StageTitle(title: tournament.title, subtitle: tournament.scheduleLine)

                    if you == nil {
                        Text(isFinal ? "You didn't finish this tournament, so you have no score."
                                     : "Your answers aren't counted until you finish.")
                            .btFont(size: 13)
                            .foregroundColor(.btMuted)
                            .btCard()
                    }

                    if let you {
                        BadgePill(text: "COMPLETED · \(you.correct) OF \(results.totalQuestions)", style: .mint)

                        HStack(spacing: 12) {
                            statCard(value: "\(you.correct) / \(results.totalQuestions)",
                                     caption: "Correct · \(you.points.formatted()) points")
                            statCard(value: "#\(you.rank)", caption: placeCaption(for: you))
                        }

                        if you.correct * 5 >= results.totalQuestions * 4 {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "checkmark.shield")
                                    .foregroundColor(.btPurpleText)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Strong finish")
                                        .btFont(size: 14, weight: .semibold)
                                        .foregroundColor(.btInk)
                                    Text("You reached \(you.correct)/\(results.totalQuestions) correct in \(tournament.sdg).")
                                        .btFont(size: 12)
                                        .foregroundColor(.btMuted)
                                }
                            }
                            .btCard(fill: .btLavenderFill)
                        }
                    }

                    // Feature 4: standings are only final once the tournament ends.
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isFinal ? "Final tournament standings" : "Standings so far")
                            .btFont(size: 16, weight: .medium)
                            .foregroundColor(.btInk)
                        if !isFinal {
                            Text("Others can still finish until \(tournament.endsAt.formatted(date: .omitted, time: .shortened)). The winner is decided then.")
                                .btFont(size: 11)
                                .foregroundColor(.btMuted)
                        } else if let winner = results.standings.first {
                            Text(winner.isYou ? "You won this tournament!" : "Winner: \(winner.name)")
                                .btFont(size: 12, weight: .semibold)
                                .foregroundColor(.btTealText)
                        }
                    }

                    VStack(spacing: 14) {
                        ForEach(rows) { standing in
                            HStack(spacing: 12) {
                                Text("\(standing.rank)")
                                    .btFont(size: 12)
                                    .foregroundColor(.btMuted)
                                    .frame(width: 22)
                                Avatar(name: standing.name)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(standing.name)
                                        .btFont(size: 14, weight: .semibold)
                                        .foregroundColor(.btInk)
                                    Text("\(standing.correct)/\(results.totalQuestions) correct")
                                        .btFont(size: 11)
                                        .foregroundColor(.btMuted)
                                }
                                Spacer()
                                Text(standing.points.formatted())
                                    .btFont(size: 14, weight: .semibold)
                                    .foregroundColor(.btInk)
                            }
                        }
                    }
                    .btCard()
                }
                .btReadableWidth()
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }

            Button("Back to tournament", action: onDone)
                .buttonStyle(BTButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
        }
        // A6: celebrate a tournament win once it is final.
        .confetti(trigger: isFinal && you?.rank == 1)
        .onChange(of: isFinal && you?.rank == 1, initial: true) { _, won in
            if won { GameEffects.celebrate() }
        }
    }

    private func placeCaption(for you: Standing) -> String {
        let shared = results.standings.filter { $0.correct == you.correct }.count > 1
        return "\(shared ? "Shared place" : "Place") of \(results.learnerCount)"
    }

    private func statCard(value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .btFont(size: 28, weight: .semibold)
                .foregroundColor(.btInk)
            Text(caption)
                .btFont(size: 11)
                .foregroundColor(.btMuted)
        }
        .btCard()
    }
}
