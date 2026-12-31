//
//  PlaySessionViewswift.swift
//  BrainTrace
//
//  Created by BP-36-201-10 on 12/12/2026.
//
//  Knockout format (Dec 2026): lobby → random group → round questions → wait for the
//  group → through to the next round or knocked out → final podium (1st, 2nd, 3rd…).
//  Where you are comes from the shared bracket, so leaving and coming back resumes.
//

import SwiftUI

struct PlaySessionView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(PlayerStore.self) private var player
    @Environment(\.dismiss) private var dismiss

    private enum Stage: Equatable { case overview, question(round: Int), feedback(round: Int) }

    @State private var stage: Stage = .overview
    @State private var showLeave = false
    @State private var showExit = false
    @State private var showBracket = false

    private var tournament: Tournament? { store.tournament(tournamentID) }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: back)

                ConnectionBanner(tournamentID: tournamentID)

                if let t = tournament {
                    content(t)
                } else {
                    Spacer()
                }
            }
        }
        .announcesNewBadges()      // Feature 10: badges unlocked by the tournament
        .hostsTournaments()        // moves rounds on
        .sheet(isPresented: $showBracket) {
            BracketView(tournamentID: tournamentID)
        }
        .alert("Leave the tournament?", isPresented: $showLeave) {
            Button("Leave tournament", role: .destructive) {
                if let t = tournament { store.leave(t) }
                dismiss()
            }
            Button("Stay in tournament", role: .cancel) {}
        } message: {
            Text("You'll give up your place. You can rejoin while places are open.")
        }
        .alert("Exit for now?", isPresented: $showExit) {
            Button("Exit", role: .destructive) { stage = .overview; dismiss() }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text("Your answers are saved, but the round clock keeps running. Come back before the round closes.")
        }
    }

    private func back() {
        switch stage {
        case .question, .feedback:
            if tournament?.isCancelled == true { dismiss() } else { showExit = true }
        case .overview: dismiss()
        }
    }

    // MARK: Flow

    @ViewBuilder
    private func content(_ t: Tournament) -> some View {
        if t.isCancelled {
            stopped(icon: "xmark.circle", title: "This tournament was cancelled",
                    text: "The organiser cancelled it, so no scores will be recorded.")
        } else {
        switch stage {
        case .question(let number):
            if let round = openRound(t, number), let q = currentQuestion(t, round) {
                let play = store.roundPlay(in: t.id, round: number)
                QuestionStage(tournament: t, round: round, question: q,
                              startedAt: { store.questionStart(for: q.id, in: t.id, round: number) },
                              number: play.currentIndex + 1, total: round.questionIDs.count,
                              onSubmit: { response in submit(response, q, number) },
                              onExit: { showExit = true })
                    .id(q.id)
            } else {
                overview(t)
            }
        case .feedback(let number):
            if let round = openRound(t, number), let q = currentQuestion(t, round) {
                let play = store.roundPlay(in: t.id, round: number)
                FeedbackStage(tournament: t, question: q, response: play.responses[q.id],
                              points: store.points(for: q, in: t, round: number),
                              roundPoints: store.score(of: store.currentUserID ?? "", in: round, of: t).points,
                              number: play.currentIndex + 1, total: round.questionIDs.count,
                              onContinue: { next(t, round) })
            } else {
                overview(t)
            }
        case .overview:
            overview(t)
        }
        }
    }

    /// The tournament can't go on: what happened, and a way out.
    private func stopped(icon: String, title: String, text: String) -> some View {
        VStack(spacing: 16) {
            message(icon: icon, title: title, text: text)
            Button("Done") { dismiss() }.buttonStyle(BTButtonStyle())
            Spacer()
        }
        .btReadableWidth()
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private func openRound(_ t: Tournament, _ number: Int) -> TournamentRound? {
        t.rounds.first { $0.number == number && !$0.isClosed }
    }

    private func currentQuestion(_ t: Tournament, _ round: TournamentRound) -> TournamentQuestion? {
        let play = store.roundPlay(in: t.id, round: round.number)
        let questions = t.questions(in: round)
        // The match is already over because someone lost connection.
        let me = store.currentUserID ?? ""
        if round.isForfeited(me) || round.group(of: me).flatMap({ round.winnerByForfeit(of: $0) }) != nil { return nil }
        return play.isFinished || !questions.indices.contains(play.currentIndex) ? nil : questions[play.currentIndex]
    }

    private func play(_ t: Tournament, _ round: TournamentRound) {
        guard Date() < round.closesAt, let q = currentQuestion(t, round) else { return }
        let answered = store.roundPlay(in: t.id, round: round.number).responses[q.id] != nil
        stage = answered ? .feedback(round: round.number) : .question(round: round.number)
    }

    private func submit(_ response: QuestionResponse, _ question: TournamentQuestion, _ round: Int) {
        store.submit(response, for: question, in: tournamentID, round: round)
        GameEffects.answer(correct: question.isCorrect(response))   // A6
        stage = .feedback(round: round)
    }

    private func next(_ t: Tournament, _ round: TournamentRound) {
        let finished = store.advance(in: t.id, round: round.number, questionCount: round.questionIDs.count)
        // Out of time: no more questions this round.
        stage = finished || Date() >= round.closesAt ? .overview : .question(round: round.number)
    }

    // MARK: Overview (driven by the shared bracket)

    private func overview(_ t: Tournament) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    StageTitle(title: t.title, subtitle: t.formatLine)
                    statusContent(t, store.status(in: t, at: now), now: now)
                }
                .btReadableWidth()
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }

    @ViewBuilder
    private func statusContent(_ t: Tournament, _ status: BracketStatus, now: Date) -> some View {
        switch status {
        case .notJoined, .notInDraw, .removed:
            message(icon: "person.crop.circle.badge.xmark",
                    title: "You're not in this bracket",
                    text: status.isRemoved ? "The organiser took you off the list for this tournament."
                        : "Groups were drawn from the players who had joined when it started.")
            bracketButton
            Button("Done") { dismiss() }.buttonStyle(BTButtonStyle())

        case .waitingForDraw where t.neverStarted(at: now):
            message(icon: "clock.badge.xmark", title: "This tournament didn't start",
                    text: "It needs at least \(Tournament.minimumPlayers) players, and someone in the app at the time. No scores were recorded.")
            Button("Done") { dismiss() }.buttonStyle(BTButtonStyle())

        case .waitingForDraw:
            LobbyStage(tournament: t, others: store.otherPlayers(in: t), now: now,
                       onLeave: { showLeave = true })

        case .upcoming(let round, let group):
            // Through from the last round: celebrate that win first.
            if let previous = t.rounds.first(where: { $0.number == round.number - 1 }),
               let won = previous.group(of: store.currentUserID ?? "") {
                GroupWinCard(tournament: t, round: previous, group: won,
                             nextText: "Next up: \(t.roundName(round).lowercased()) in \(clockText(Int(round.startedAt.timeIntervalSince(now).rounded(.up))))")
            }
            roundIntro(t, round, group,
                       headline: "\(t.roundName(round)) starts in \(clockText(Int(round.startedAt.timeIntervalSince(now).rounded(.up))))",
                       detail: round.number == 1 ? "You've been drawn into a group. Get ready!"
                                                 : "Here's your next group.")
            miniBracket(t)

        case .playing(let round, let group) where now >= round.closesAt:
            message(icon: "clock", title: "Time's up · \(t.roundName(round))",
                    text: "The answers you gave count. The next step appears in a few seconds.")
            GroupCard(tournament: t, round: round, group: group, title: "Your group")
            miniBracket(t)

        case .playing(let round, let group):
            let started = !store.roundPlay(in: t.id, round: round.number).responses.isEmpty
            roundIntro(t, round, group,
                       headline: "\(t.roundName(round)) · your group",
                       detail: "Win this match to move up the bracket. Lose and you're eliminated. Answer \(round.questionIDs.count.counted("question")): right and fast scores best. Closes in \(clockText(max(0, Int(round.closesAt.timeIntervalSince(now))))).")
            Button(started ? "Continue round" : "Start \(t.roundName(round).lowercased())") { play(t, round) }
                .buttonStyle(BTButtonStyle())

        case .waitingForGroup(let round, let group):
            WaitingForGroupCard(tournament: t, round: round, group: group, now: now)
            GroupCard(tournament: t, round: round, group: group, title: "Your group · live")
            OtherGroupsSection(tournament: t, round: round)
            miniBracket(t)

        case .wonByForfeit(let round, let group):
            GroupWinCard(tournament: t, round: round, group: group,
                         nextText: round.isFinal ? "The final standings are on their way."
                             : "Stay here. The next round starts when the other groups are done.")
            OtherGroupsSection(tournament: t, round: round)
            miniBracket(t)

        case .forfeited(let round, let group):
            message(icon: "wifi.slash", title: "You were disconnected",
                    text: "You didn't get back within a minute, so this match went on without you.")
            GroupCard(tournament: t, round: round, group: group, title: "Your group")
            miniBracket(t)
            Button("Done") { dismiss() }.buttonStyle(BTButtonStyle())

        case .advanced(let round):
            if let group = round.group(of: store.currentUserID ?? "") {
                GroupWinCard(tournament: t, round: round, group: group,
                             nextText: "The next round is being drawn. Stay here.")
            }
            miniBracket(t)

        case .eliminated(let round, let place):
            if let group = round.group(of: store.currentUserID ?? "") {
                KnockoutCard(tournament: t, round: round, group: group, place: place)
                GroupCard(tournament: t, round: round, group: group, title: "Your group")
            }
            if !t.isComplete, let live = t.openRound {
                OtherGroupsSection(tournament: t, round: live)
            }
            miniBracket(t)
            Button("Done") { dismiss() }.buttonStyle(BTButtonStyle())
                .onAppear { TournamentHistory.recordIfFinished(t, store: store, player: player) }

        case .finished(let place):
            FinalResultsStage(tournament: t, standings: store.standings(for: t), yourPlace: place,
                              isChampion: t.championID != nil && t.championID == store.currentUserID)
            bracketButton
            Button("Back to tournament") { dismiss() }.buttonStyle(BTButtonStyle())
                .onAppear { TournamentHistory.recordIfFinished(t, store: store, player: player) }
        }
    }

    private var bracketButton: some View {
        Button("View bracket") { showBracket = true }
            .buttonStyle(BTButtonStyle(kind: .secondary))
    }

    /// The branches, small enough to scroll around in place; tap to open the full bracket.
    private func miniBracket(_ t: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Bracket")
                    .btFont(size: 17, weight: .semibold)
                    .foregroundColor(.btInk)
                Spacer()
                Button("Full screen") { showBracket = true }
                    .btFont(size: 13, weight: .semibold)
                    .foregroundColor(.btTealText)
            }
            BracketTreeView(tournament: t)
                .frame(height: 300)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color.btSurface.opacity(0.6)))
                .clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }

    @ViewBuilder
    private func roundIntro(_ t: Tournament, _ round: TournamentRound, _ group: MatchGroup,
                            headline: String, detail: String) -> some View {
        let me = store.currentUserID ?? ""
        let rivals = group.playerIDs.filter { $0 != me }

        VStack(alignment: .leading, spacing: 10) {
            BadgePill(text: round.isFinal ? "FINAL" : "ROUND \(round.number)", style: .mint)
            Text(headline)
                .btFont(size: 22, weight: .semibold)
                .foregroundColor(.btInk)
            Text(detail)
                .btFont(size: 13)
                .foregroundColor(.btMuted)
        }
        .btCard(fill: .btMintFill)

        VStack(alignment: .leading, spacing: 14) {
            Text(rivals.isEmpty ? "Bye: you go straight through" : "You vs")
                .btFont(size: 16, weight: .medium)
                .foregroundColor(.btInk)
            if rivals.isEmpty {
                Text("No one was drawn with you this round. You can still play for points.")
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
            }
            ForEach(rivals, id: \.self) { id in
                HStack(spacing: 12) {
                    InitialsAvatar(name: store.name(of: id))
                    Text(store.name(of: id))
                        .btFont(size: 14, weight: .semibold)
                        .foregroundColor(.btInk)
                    Spacer()
                    if round.startedAt <= Date() {
                        let s = store.score(of: id, in: round, of: t)
                        Text(s.isFinished ? "Finished" : s.answered > 0 ? "Playing" : "Not started")
                            .btFont(size: 12)
                            .foregroundColor(.btMuted)
                    }
                }
            }
        }
        .btCard()
    }

    private func message(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .btFont(size: 22)
                .foregroundColor(.btTealText)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .btFont(size: 17, weight: .semibold)
                    .foregroundColor(.btInk)
                Text(text)
                    .btFont(size: 13)
                    .foregroundColor(.btMuted)
            }
        }
        .btCard(fill: .btMintFill)
    }
}

private extension BracketStatus {
    var isRemoved: Bool { if case .removed = self { true } else { false } }
}

// MARK: - Lost connection

/// Above the match: an opponent (or this phone) lost connection, with the time left to come back.
private struct ConnectionBanner: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let text = text(at: context.date) {
                HStack(spacing: 14) {
                    ProgressView()
                        .controlSize(.large)
                        .tint(.btPrimary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(text.title)
                            .btFont(size: 15, weight: .semibold)
                            .foregroundColor(.btInk)
                        Text(text.detail)
                            .btFont(size: 13)
                            .monospacedDigit()
                            .foregroundColor(.btMuted)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.btTile))
                .btReadableWidth()
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func text(at now: Date) -> (title: String, detail: String)? {
        guard let t = store.tournament(tournamentID), !t.isCancelled, let me = store.currentUserID,
              let round = t.openRound, now >= round.startedAt, now < round.closesAt,
              let group = round.group(of: me), !group.isBye,
              !round.isForfeited(me), round.winnerByForfeit(of: group) == nil else { return nil }

        if store.isOffline(at: now) {
            return ("You're offline. Reconnecting…", "Get back within a minute, or you lose this match.")
        }
        let missing = group.playerIDs.filter { $0 != me }.compactMap { id in
            store.reconnectDeadline(for: id, in: round, of: t, at: now).map { (id: id, deadline: $0) }
        }
        guard let first = missing.min(by: { $0.deadline < $1.deadline }) else { return nil }

        let title = missing.count == 1 ? "Waiting for opponent to reconnect" : "Waiting for \(missing.count) opponents to reconnect"
        let name = store.name(of: first.id)
        if first.deadline > round.closesAt {      // the round's own clock runs out first
            return (title, "\(name) lost connection · round closes in \(seconds(until: round.closesAt, now))")
        }
        let rivalsLeft = group.playerIDs.filter { $0 != me && !round.isForfeited($0) }.count
        return (title, "\(name) has \(seconds(until: first.deadline, now)) to come back"
                + (rivalsLeft == 1 ? ", or you win." : ", or they're out."))
    }

    private func seconds(until date: Date, _ now: Date) -> String {
        clockText(max(0, Int(date.timeIntervalSince(now).rounded(.up))))
    }
}

#Preview("Opponent disconnected") {
    let store = TournamentStore.previewDisconnect()
    PlaySessionView(tournamentID: store.tournaments.first?.id ?? UUID())
        .environment(store)
        .previewEnvironment()
}

#Preview("Won: opponent didn't reconnect") {
    let store = TournamentStore.previewDisconnect(outOfTime: true)
    PlaySessionView(tournamentID: store.tournaments.first?.id ?? UUID())
        .environment(store)
        .previewEnvironment()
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

struct InitialsAvatar: View {
    let name: String

    var body: some View {
        Text(name.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined().uppercased())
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
    let now: Date
    let onLeave: () -> Void

    private var enoughPlayers: Bool { others.count + 1 >= Tournament.minimumPlayers }

    private var remaining: Int {
        max(0, Int(tournament.startsAt.timeIntervalSince(now).rounded(.up)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(remaining > 0 ? "LOBBY OPEN" : "STARTING")
                        .btFont(size: 10, weight: .bold)
                        .foregroundColor(.btTealText)
                    Spacer()
                    Text("\(tournament.participantCount) JOINED")
                        .btFont(size: 10, weight: .bold)
                        .foregroundColor(.btTealText)
                }
                Text(remaining > 0 ? clockText(remaining) : enoughPlayers ? "Drawing groups…" : "Not enough players")
                    .font(.system(size: remaining > 0 ? 44 : 30, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.btInk)
                Text(remaining > 0 ? "Until the draw · Starts at \(tournament.startTimeText)"
                                   : enoughPlayers ? "Random groups are being drawn. Stay here."
                                   : "At least \(Tournament.minimumPlayers) players are needed to start.")
                    .btFont(size: 13)
                    .foregroundColor(.btInk)
                if enoughPlayers {
                    Text("You're in. It starts by itself, so stay here.")
                        .btFont(size: 12)
                        .foregroundColor(.btTealText)
                }
            }
            .btCard(fill: .btMintFill)

            VStack(alignment: .leading, spacing: 10) {
                Label("How it works", systemImage: "trophy")
                    .btFont(size: 15, weight: .semibold)
                    .foregroundColor(.btInk)
                Group {
                    Text("• You're drawn at random into \(tournament.groupSize == 2 ? "a 1-on-1 duel" : "a group of \(tournament.groupSize)").")
                    Text("• Everyone in the group answers the same \(tournament.questionsPerRound == 1 ? "question" : "\(tournament.questionsPerRound) questions").")
                    Text("• Only the group winner moves up the bracket. Everyone else is eliminated.")
                    Text("• The match is decided on score: up to 100 a question, more for faster right answers.")
                    Text("• Keep winning until the final crowns the champion.")
                }
                .btFont(size: 12)
                .foregroundColor(.btMuted)
            }
            .btCard()

            VStack(spacing: 14) {
                lobbyRow(name: "You", detail: tournament.levelText)
                ForEach(others, id: \.self) { name in
                    lobbyRow(name: name, detail: "Joined")
                }
                if others.isEmpty {
                    Text("No one else has joined yet")
                        .btFont(size: 11)
                        .foregroundColor(.btMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .btCard()

            Button("Leave tournament", action: onLeave)
                .btFont(size: 14, weight: .medium)
                .foregroundColor(.btTealText)
                .frame(maxWidth: .infinity)
        }
    }

    private func lobbyRow(name: String, detail: String?) -> some View {
        HStack(spacing: 12) {
            InitialsAvatar(name: name)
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
        }
    }
}

// MARK: - 2. Question

private struct QuestionStage: View {
    let tournament: Tournament
    let round: TournamentRound
    let question: TournamentQuestion
    /// When the question was first shown (saved), so reopening keeps the same deadline.
    let startedAt: () -> Date
    let number: Int
    let total: Int
    let onSubmit: (QuestionResponse) -> Void
    let onExit: () -> Void

    @State private var draft: AnswerDraft
    @State private var deadline = Date()
    @State private var now = Date()
    @State private var submitted = false

    init(tournament: Tournament, round: TournamentRound, question: TournamentQuestion,
         startedAt: @escaping () -> Date, number: Int, total: Int,
         onSubmit: @escaping (QuestionResponse) -> Void, onExit: @escaping () -> Void) {
        self.tournament = tournament
        self.round = round
        self.question = question
        self.startedAt = startedAt
        self.number = number
        self.total = total
        self.onSubmit = onSubmit
        self.onExit = onExit
        _draft = State(initialValue: AnswerDraft(for: question))
    }

    private var remaining: Int {
        max(0, Int(deadline.timeIntervalSince(now).rounded(.up)))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    StageTitle(title: tournament.roundName(round), subtitle: "Question \(number) of \(total)")

                    HStack {
                        BadgePill(text: question.kind.title.uppercased(), style: .mint)
                        Spacer()
                        Text(clockText(remaining))
                            .btFont(size: 16, weight: .medium)
                            .monospacedDigit()
                            .foregroundColor(remaining <= 10 ? .btDanger : .btInk)
                    }

                    ProgressTrack(value: Double(number) / Double(max(total, 1)))

                    TournamentQuestionText(question: question)
                        .btCard()
                        .btMascotOnTop()

                    AnswerInputView(question: question, draft: $draft, onSubmitText: {
                        if draft.isReady(for: question) { submit() }
                    })
                }
                .btReadableWidth()
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: 10) {
                Button("Submit answer") { submit() }
                    .buttonStyle(BTButtonStyle())
                    .disabled(!draft.isReady(for: question))
                    .opacity(draft.isReady(for: question) ? 1 : 0.5)

                Button("Exit safely · Confirm before leaving", action: onExit)
                    .btFont(size: 11)
                    .foregroundColor(.btMuted)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .onAppear {
            now = Date()
            // Never past the end of the round.
            deadline = min(startedAt().addingTimeInterval(Double(tournament.secondsPerQuestion)), round.closesAt)
        }
        .task {
            while !Task.isCancelled && !submitted {
                now = Date()
                if remaining == 0 { submit() }       // out of time: whatever was picked counts
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    private func submit() {
        guard !submitted else { return }
        submitted = true
        onSubmit(draft.response(for: question))
    }
}

// MARK: - 3. Feedback

private struct FeedbackStage: View {
    let tournament: Tournament
    let question: TournamentQuestion
    let response: QuestionResponse?
    let points: Int
    let roundPoints: Int
    let number: Int
    let total: Int
    let onContinue: () -> Void

    private var isCorrect: Bool { question.isCorrect(response) }

    /// "+87 points" with the running total for the round.
    private var pointsBanner: some View {
        HStack(spacing: 12) {
            Text(isCorrect ? "+\(points)" : "+0")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(isCorrect ? .btTealText : .btMuted)
            VStack(alignment: .leading, spacing: 2) {
                Text(isCorrect ? (points >= 90 ? "Lightning fast!" : points >= 70 ? "Quick answer" : "Got there!")
                               : "No points this time")
                    .btFont(size: 14, weight: .semibold)
                    .foregroundColor(.btInk)
                Text("\(roundPoints) points this round")
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
            }
            Spacer()
        }
        .btCard(fill: isCorrect ? .btMintFill : .btSurface)
    }

    private var headline: String {
        if isCorrect { return "Correct!" }
        return response?.isEmpty ?? true ? "Time ran out" : "Not quite"
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    StageTitle(title: headline, subtitle: "\(tournament.title) · Question \(number) of \(total)")

                    pointsBanner

                    TournamentQuestionText(question: question, size: 18)

                    AnswerReviewView(question: question, response: response)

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

            Button(number >= total ? "Finish round" : "Next question", action: onContinue)
                .buttonStyle(BTButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
        }
    }
}

// MARK: - 4. Final results

private struct FinalResultsStage: View {
    let tournament: Tournament
    let standings: [Standing]
    let yourPlace: Int
    /// You won the final (being first in a tournament that ended early isn't a win).
    let isChampion: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isChampion {
                ChampionHero(tournament: tournament)
            }

            BadgePill(text: "FINAL STANDINGS", style: .mint)
            if tournament.championID == nil {
                Text("The organiser ended this tournament before the final, so there's no champion.")
                    .btFont(size: 13)
                    .foregroundColor(.btMuted)
            }

            PodiumView(standings: standings)

            if !isChampion, let you = standings.first(where: \.isYou) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(you.resultText)
                        .btFont(size: 20, weight: .semibold)
                        .foregroundColor(.btInk)
                    Text("You finished \(you.placeText) out of \(standings.count) players")
                        .btFont(size: 12)
                        .foregroundColor(.btMuted)
                }
                .btCard(fill: yourPlace <= 3 ? .btLavenderFill : .btSurface)
            }

            StandingsList(standings: standings)
        }
        // A6: celebrate a tournament win.
        .confetti(trigger: isChampion)
        .onAppear { if isChampion { GameEffects.celebrate() } }
    }
}

// MARK: - Podium and standings (also used by the results dashboard)

struct PodiumView: View {
    let standings: [Standing]

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            step(standings.count > 1 ? standings[1] : nil, height: 70, medal: "2")
            step(standings.first, height: 100, medal: "1")
            step(standings.count > 2 ? standings[2] : nil, height: 50, medal: "3")
        }
        .frame(maxWidth: .infinity)
        .btCard()
    }

    @ViewBuilder
    private func step(_ standing: Standing?, height: CGFloat, medal: String) -> some View {
        VStack(spacing: 6) {
            if let standing {
                if medal == "1" && standing.resultText == "Champion" {
                    Image(systemName: "crown.fill").foregroundColor(.btWarm)
                }
                InitialsAvatar(name: standing.name)
                Text(standing.name)
                    .btFont(size: 12, weight: standing.isYou ? .bold : .semibold)
                    .foregroundColor(.btInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            // Shared places in a knockout (e.g. two semi-final losers are both "3rd–4th").
            Text(standing?.placeText ?? ordinal(Int(medal) ?? 0))
                .btFont(size: 16, weight: .bold)
                .foregroundColor(Color.btOnPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(RoundedRectangle(cornerRadius: 12)
                    .fill(medal == "1" ? Color.btWarm : Color.btButtonGreen.opacity(medal == "2" ? 0.85 : 0.6)))
        }
        .frame(maxWidth: .infinity)
        .opacity(standing == nil ? 0.3 : 1)
        .accessibilityElement(children: .combine)
    }
}

struct StandingsList: View {
    let standings: [Standing]
    var tournament: Tournament? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Standings")
                .btFont(size: 16, weight: .medium)
                .foregroundColor(.btInk)
            ForEach(standings) { standing in
                PlayerProfileButton(uid: standing.playerID, name: standing.name) {
                HStack(spacing: 12) {
                    Text(standing.placeText)
                        .btFont(size: 12, weight: .semibold)
                        .foregroundColor(standing.rank <= 3 && !standing.isStillIn ? .btWarmText : .btMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 58, alignment: .leading)
                    InitialsAvatar(name: standing.name)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(standing.name)
                            .btFont(size: 14, weight: standing.isYou ? .bold : .semibold)
                            .foregroundColor(.btInk)
                        Text(standing.resultText)
                            .btFont(size: 11)
                            .foregroundColor(.btMuted)
                    }
                    Spacer()
                    resultIcon(standing)
                }
                .accessibilityElement(children: .combine)
                }
            }
        }
        .btCard()
    }

    @ViewBuilder
    private func resultIcon(_ standing: Standing) -> some View {
        if standing.resultText == "Champion" {
            Image(systemName: "trophy.fill").foregroundColor(.btWarm)
        } else if standing.isStillIn {
            Image(systemName: "arrow.up.right.circle.fill").foregroundColor(.btButtonGreen)
        } else {
            Image(systemName: "xmark.circle").foregroundColor(.btMuted.opacity(0.6))
        }
    }
}
