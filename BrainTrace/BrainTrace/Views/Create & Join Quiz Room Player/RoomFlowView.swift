//
//  RoomFlowView.swift
//  BrainTrace
//
//  Feature 3 · Create & Join Quiz Room (Sayed Ali).
//  Figma 04 / 05: lobby → match → results, shown full screen once you have
//  created or joined a room. Everything follows the live Firestore room.
//
//  On the results screen the match is saved to your history (level, streak,
//  mastery, badges, season points).
//  When exactly two players tie for first, the Tie Breaker (Feature 9 · Mujtaba)
//  opens on both phones. It plays against the real other player through this
//  room, so both phones judge the same answers and agree on the winner. The
//  tie-breaker then saves the match instead of this screen.
//  "Show results without waiting" only counts a win once nobody still playing
//  can catch you.
//  Results also show the progress the match earned (Feature 5), and "Play again"
//  opens a rematch with the same setup that the others can join in one tap.
//

import SwiftUI

/// The code of the room to open. Identifiable so it can drive a full-screen cover.
struct RoomEntry: Identifiable, Hashable {
    let code: String
    var id: String { code }
}

struct RoomFlowView: View {
    let userID: String
    /// Changes when the players move on to a rematch ("Play again").
    @State private var code: String

    init(code: String, userID: String) {
        self.userID = userID
        _code = State(initialValue: code)
    }

    var body: some View {
        // A new identity for each room, so a rematch starts with fresh state.
        RoomFlow(code: code, userID: userID, onNextRoom: { code = $0 })
            .id(code)
    }
}

/// One room from lobby to results.
private struct RoomFlow: View {
    let onNextRoom: (String) -> Void
    @State private var session: RoomSession
    @Environment(\.dismiss) private var dismiss

    @State private var stopWaiting = false
    /// Goes up when the lobby or the match runs out of time, so the screen is checked again.
    @State private var timeouts = 0
    @State private var hasRecorded = false

    // Tie Breaker (Feature 9)
    @State private var tieBreaker: TieBreakerViewModel?
    @State private var tieBreakerRivalID: String?
    @State private var showTieBreaker = false
    /// Who won the tie-breaker, once it's saved (nil = not played, or first place is shared).
    @State private var tieWinner: TieBreakerSide?

    // Progress earned (Feature 5): your totals just before this match was saved.
    @State private var progressBefore: (matches: Int, experience: Int)?

    // Play again (Feature 5)
    @State private var isMovingOn = false
    @State private var rematchError: String?

    init(code: String, userID: String, onNextRoom: @escaping (String) -> Void) {
        self.onNextRoom = onNextRoom
        _session = State(initialValue: RoomSession(code: code, userID: userID))
    }

    var body: some View {
        NavigationStack {
            content
                .background(BrainTraceBackground())
                .navigationDestination(isPresented: $showTieBreaker) {
                    if let tieBreaker {
                        TieBreakerView(viewModel: tieBreaker)
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text("Brain Trace").font(.headline)
                            .foregroundStyle(Color.btInk)
                    }
                }
        }
        .task {
            RoomSettler.openRoom = session.code
            session.startListening()
        }
        // Remembered as soon as you finish, so the match counts even if you close the app now.
        .onChange(of: session.me?.finished ?? false, initial: true) {
            guard session.me?.finished == true, !hasRecorded,
                  !SavedRooms.contains(session.code, userID: session.userID) else { return }
            RoomSettler.add(session.code, userID: session.userID)
        }
        .announcesNewBadges()      // Feature 10: badges unlocked by this match (tie-breakers show their own)
        .onDisappear {
            tieBreaker?.leaveIfUnfinished()
            session.stopListening()
            if RoomSettler.openRoom == session.code { RoomSettler.openRoom = nil }
            RoomSettler.settle(userID: session.userID)
        }
        .onChange(of: resultsAreFinal, initial: true) {
            if resultsAreFinal { recordResult() }
        }
        // Finished rooms are closed by the host (they would otherwise stay "playing" forever).
        .onChange(of: timeouts >= 0 && (session.room?.everyoneFinished ?? false), initial: true) {
            // You didn't wait for the others: now the real winner is known.
            if hasRecorded, let room = session.room, room.everyoneFinished {
                RoomSettler.apply(room, userID: session.userID)
            }
            Task { await session.closeAfterMatch() }
        }
        // A lobby nobody started in time closes.
        .task(id: session.room?.lobbyClosesAt) {
            guard let closes = session.room?.lobbyClosesAt, await wait(until: closes) else { return }
            timeouts += 1
            await session.closeExpiredLobby()
        }
        // Players who disappeared no longer hold up the results.
        .task(id: session.room?.resultsDueAt) {
            guard let due = session.room?.resultsDueAt, await wait(until: due) else { return }
            timeouts += 1
        }
        // Tie Breaker: pass the other player's choice and answers on as they arrive.
        .onChange(of: tieBreakerRival) {
            guard let rival = tieBreakerRival else { return }
            tieBreaker?.receiveOpponent(vote: rival.tieBreakerVote, answers: rival.tieBreakerAnswers)
        }
    }

    /// false if the screen went away first.
    private func wait(until date: Date) async -> Bool {
        try? await Task.sleep(for: .seconds(max(0, date.timeIntervalSinceNow) + 0.1))
        return !Task.isCancelled
    }

    private var tieBreakerRival: RoomPlayer? {
        tieBreakerRivalID.flatMap { session.room?.player($0) }
    }

    // MARK: Progress earned

    /// Shown once this match is in your history (saved here, or by the tie-breaker).
    private var progressEarned: RoomProgress? {
        guard let before = progressBefore else { return nil }
        let store = PlayerStore.shared
        guard store.matches.count > before.matches else { return nil }
        return RoomProgress(experienceBefore: before.experience,
                            experienceNow: store.experience,
                            streak: store.streak)
    }

    // MARK: Play again

    /// Another player's rematch you can join (the host's first, if they made one).
    private var rematchOffer: RoomPlayer? {
        session.room?.players.first { $0.id != session.userID && $0.nextRoom != nil }
    }

    /// Joins someone's rematch, or opens a new one with the same setup.
    private func playAgain() {
        guard let room = session.room, !isMovingOn else { return }
        isMovingOn = true
        rematchError = nil
        let store = PlayerStore.shared
        let offer = rematchOffer
        Task {
            defer { isMovingOn = false }
            do {
                var joined: String?
                if let offered = offer?.nextRoom {
                    do {
                        joined = try await RoomService.join(code: offered, userID: session.userID,
                                                            name: store.displayName,
                                                            avatar: store.settings.avatar)
                    } catch RoomError.codeExpired, RoomError.alreadyStarted, RoomError.full,
                            RoomError.closed, RoomError.notFound {
                        // Their rematch can't take you any more: open a new one instead.
                    }
                }
                let next: String
                if let joined {
                    next = joined
                } else {
                    next = try await RoomService.createRematch(of: room, hostID: session.userID,
                                                               name: store.displayName,
                                                               avatar: store.settings.avatar)
                    await session.announceNextRoom(next)
                }
                tieBreaker?.leaveIfUnfinished()
                onNextRoom(next)
            } catch {
                rematchError = RoomError(error).localizedDescription
            }
        }
    }

    /// Leaving the room also leaves an unfinished tie-breaker, so the other player isn't left waiting.
    /// Leaving before everyone has finished still saves your match first.
    private func leaveRoom() {
        if session.me?.finished == true {
            recordResult(isLeaving: true)
            // Gone before the others finished: if someone ties with you, they share first place
            // straight away instead of being offered a tie-breaker nobody will answer.
            if session.room?.everyoneFinished == false {
                Task { [session] in await session.sendTieBreakerVote(.keep) }
            }
        }
        tieBreaker?.leaveIfUnfinished()
        dismiss()
    }

    @ViewBuilder
    private var content: some View {
        if timeouts >= 0, let room = session.room, room.isLobbyExpired {
            RoomMessageView(icon: "clock.badge.xmark", title: "This room timed out",
                            message: "A match has to start within 15 minutes of opening the room. Create a new one to play.") { dismiss() }
        } else if session.isGone && !(session.me?.finished ?? false) {
            RoomGoneView { dismiss() }
        } else if let room = session.room, let me = session.me {
            switch room.status {
            case .lobby:
                RoomLobbyView(session: session, room: room, onLeave: { dismiss() })
            case .playing, .closed:
                if me.finished {
                    RoomResultsView(room: room, userID: session.userID,
                                    isFinal: resultsAreFinal,
                                    tieBreaker: tieBreaker,
                                    tieWinner: tieWinner,
                                    onOpenTieBreaker: { showTieBreaker = true },
                                    progress: progressEarned,
                                    rematch: rematchOffer,
                                    isMovingOn: isMovingOn,
                                    rematchError: rematchError,
                                    onPlayAgain: playAgain,
                                    onStopWaiting: {
                                        stopWaiting = true
                                        // As when leaving: a later tie is shared, nobody waits for you.
                                        Task { [session] in await session.sendTieBreakerVote(.keep) }
                                    },
                                    onDone: leaveRoom)
                } else {
                    RoomMatchView(session: session, room: room, me: me, onExit: { dismiss() })
                }
            }
        } else if let message = session.errorMessage {
            RoomMessageView(icon: "wifi.exclamationmark", title: "Can't reach the room",
                            message: message) { dismiss() }
        } else {
            ProgressView("Opening room \(session.code)…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Everyone has finished (or you chose not to wait for the rest).
    private var resultsAreFinal: Bool {
        guard let room = session.room, session.me?.finished == true else { return false }
        return (timeouts >= 0 && room.everyoneFinished) || stopWaiting
    }

    /// Saves the match once. You win if you finish first (alone or shared) and
    /// nobody who is still playing can overtake you.
    /// `isLeaving`: you tapped Done, so no tie-breaker opens.
    private func recordResult(isLeaving: Bool = false) {
        guard !hasRecorded, let room = session.room,
              let mine = room.standings.first(where: { $0.id == session.userID }) else { return }
        hasRecorded = true
        // Saved on an earlier visit (you left early, then reopened the room with its code).
        let recordID = RoomSettler.recordID(room.code, userID: session.userID)
        guard !SavedRooms.contains(room.code, userID: session.userID),
              !PlayerStore.shared.matches.contains(where: { $0.id == recordID }) else {
            // The history knows how a tie-breaker ended.
            tieWinner = PlayerStore.shared.matches.first { $0.id == recordID }?
                .tieBreakerWon.map { $0 ? .player : .opponent }
            return
        }
        // Nothing answered: you didn't really play, so it's not a match in your history.
        guard mine.player.hasAnswered else {
            RoomSettler.remove(room.code, userID: session.userID)
            return
        }
        progressBefore = (PlayerStore.shared.matches.count, PlayerStore.shared.experience)

        // Two players tied for first: the tie-breaker decides and saves the match.
        if !isLeaving, let rival = room.tiedRival(for: session.userID) {
            RoomSettler.remove(room.code, userID: session.userID)
            startTieBreaker(room: room, mine: mine, rival: rival)
            return
        }

        let won = !room.isUnranked && room.players.count > 1 && mine.score > 0 && mine.rank == 1
            && !room.canBeOvertaken(score: mine.score, by: session.userID)
        let shared = won && room.standings.filter { $0.rank == 1 }.count > 1
        PlayerStore.shared.record(MatchRecord(id: recordID,
                                              date: Date(),
                                              subject: room.subject,
                                              mode: .room,
                                              difficultyLevel: room.difficultyLevel,
                                              questionsCorrect: mine.correct,
                                              questionsTotal: room.questions.count,
                                              won: won,
                                              sharedFirst: shared ? true : nil,
                                              unranked: room.isUnranked ? true : nil,
                                              customSubject: room.customSubject))
        SavedRooms.add(room.code, userID: session.userID)
    }

    private func startTieBreaker(room: QuizRoom, mine: RoomStanding, rival: RoomStanding) {
        let third = room.standings.first { $0.rank > 1 }
        let link = TieBreakerRoomLink(
            code: room.code,
            playerWinsExactTies: session.userID < rival.id,   // same answer on both phones
            sendVote: { [session] vote in await session.sendTieBreakerVote(vote) },
            sendAnswers: { [session] answers in await session.sendTieBreakerAnswers(answers) },
            matchID: RoomSettler.recordID(room.code, userID: session.userID),
            onSaved: { [session] winner in
                SavedRooms.add(room.code, userID: session.userID)
                tieWinner = winner
            })
        let match = TiedMatch(subject: room.subject,
                              mode: .room,
                              opponentName: rival.player.name,
                              points: mine.score,
                              questionsTotal: room.questions.count,
                              questionsCorrect: mine.correct,
                              difficultyLevel: room.difficultyLevel,
                              thirdPlace: third.map { "\($0.player.name) · \($0.score)" },
                              room: link)
        let viewModel = TieBreakerViewModel(match: match)
        if let vote = mine.player.tieBreakerVote {
            // You were already in this tie-breaker and closed the app.
            viewModel.resume(previousVote: vote, opponentVote: rival.player.tieBreakerVote)
        }
        // The other player may already have chosen.
        viewModel.receiveOpponent(vote: rival.player.tieBreakerVote, answers: rival.player.tieBreakerAnswers)
        tieBreaker = viewModel
        tieBreakerRivalID = rival.id
        showTieBreaker = true
    }
}

/// The rooms already in your match history, so reopening one never saves it twice.
private enum SavedRooms {
    private static func key(_ userID: String) -> String { "braintrace.room.saved.\(userID)" }

    static func contains(_ code: String, userID: String) -> Bool {
        (UserDefaults.standard.stringArray(forKey: key(userID)) ?? []).contains(code)
    }

    static func add(_ code: String, userID: String) {
        let codes = (UserDefaults.standard.stringArray(forKey: key(userID)) ?? []) + [code]
        UserDefaults.standard.set(Array(codes.suffix(50)), forKey: key(userID))
    }
}

/// When the current question runs out, kept on the phone so closing the room or the app
/// doesn't restart the timer. One entry per room; removed once the question is answered.
private enum QuestionDeadline {
    private static func key(_ code: String, _ userID: String) -> String {
        "braintrace.room.deadline.\(userID).\(code)"
    }

    /// The saved deadline for this question, or a new one if it's being shown for the first time.
    static func resume(code: String, userID: String, index: Int, seconds: Int) -> Date {
        let fresh = Date().addingTimeInterval(Double(seconds))
        if let saved = UserDefaults.standard.dictionary(forKey: key(code, userID)),
           saved["index"] as? Int == index, let ends = saved["ends"] as? Date {
            return min(ends, fresh)
        }
        UserDefaults.standard.set(["index": index, "ends": fresh], forKey: key(code, userID))
        return fresh
    }

    static func clear(code: String, userID: String) {
        UserDefaults.standard.removeObject(forKey: key(code, userID))
    }
}

extension QuizRoom {
    /// The most points a player can still end with (100 per question left).
    fileprivate func bestPossibleScore(of player: RoomPlayer) -> Int {
        player.score(in: questions) + max(0, questions.count - player.answers.count) * 100
    }

    /// The one other player you tied with for first, once everyone has finished.
    /// nil if you aren't tied, nobody scored, or three or more players share first. Also nil if
    /// they left without finishing (you share first), or the room is unranked.
    fileprivate func tiedRival(for userID: String) -> RoomStanding? {
        guard everyoneFinished, !isUnranked else { return nil }
        let leaders = standings.filter { $0.rank == 1 }
        guard leaders.count == 2, let mine = leaders.first(where: { $0.id == userID }),
              mine.score > 0 else { return nil }
        return leaders.first { $0.id != userID && $0.player.finished }
    }

    /// true while someone still playing could end with more than `score` points.
    fileprivate func canBeOvertaken(score: Int, by userID: String) -> Bool {
        !isTimeUp && players.contains { $0.id != userID && !$0.finished && bestPossibleScore(of: $0) > score }
    }
}

// MARK: - Lobby (Figma 04 · 02 Invite & lobby)

private struct RoomLobbyView: View {
    let session: RoomSession
    let room: QuizRoom
    let onLeave: () -> Void

    @State private var showLeave = false
    @State private var copied = false
    /// false once the 5 minutes for joining are over.
    @State private var codeOpen = true

    private var openSeats: Int { !codeOpen ? 0 : max(0, min(room.capacity, 8) - room.players.count) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        BTEyebrow(text: "ROOM LOBBY")
                        Text("Ready when you are.")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text(room.summary)
                            .foregroundStyle(Color.btMuted)
                    }

                    inviteCard

                    VStack(alignment: .leading, spacing: 10) {
                        BTSectionTitle(text: "PLAYERS · \(room.players.count) OF \(room.capacity)")
                        BTRowGroup {
                            ForEach(room.players) { player in
                                PlayerProfileButton(uid: player.id, name: player.name) { playerRow(player) }
                                Divider()
                            }
                            ForEach(0..<openSeats, id: \.self) { _ in
                                openSeatRow
                                Divider()
                            }
                        }
                    }

                    Text("Best with 2–4 players. The host starts once at least 2 players are ready.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)

                    if let closes = room.lobbyClosesAt {
                        Text("The match has to start by \(closes.formatted(date: .omitted, time: .shortened)), or the room closes.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }

                    if let error = session.errorMessage {
                        BTErrorText(message: error)
                    }
                }
                .btReadableWidth()
                .padding()
            }

            VStack(spacing: 12) {
                if session.isHost {
                    Button("Start match") { Task { await session.startMatch() } }
                        .buttonStyle(BTPrimaryButtonStyle())
                        .disabled(!session.canStart)
                        .opacity(session.canStart ? 1 : 0.5)
                    if !session.canStart {
                        Text(!codeOpen && room.players.count < 2
                             ? "Nobody joined in time. Close this room and create a new one."
                             : "Waiting for another player to be ready…")
                            .font(.caption)
                            .foregroundStyle(Color.btMuted)
                    }
                } else {
                    let ready = session.me?.ready ?? false
                    Button(ready ? "✓ You're ready" : "I'm ready") {
                        Task { await session.setReady(!ready) }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    Text(ready ? "Waiting for the host to start. Tap again if you're not ready." : "Tap when you're set.")
                        .font(.caption)
                        .foregroundStyle(Color.btMuted)
                }

                Button(session.isHost ? "Close room" : "Leave room") { showLeave = true }
                    .buttonStyle(BTSecondaryButtonStyle())
            }
            .padding()
        }
        // Stops new players once the code closes. Everyone already here can still play.
        .task(id: room.codeClosesAt) {
            codeOpen = room.isCodeOpen
            guard codeOpen, let closes = room.codeClosesAt else { return }
            try? await Task.sleep(for: .seconds(max(0, closes.timeIntervalSinceNow)))
            if !Task.isCancelled { codeOpen = false }
        }
        // Alerts sit in the middle of the screen (dialogs were anchored at the top).
        .alert(session.isHost ? "Close the room?" : "Leave the room?", isPresented: $showLeave) {
            Button(session.isHost ? "Close room" : "Leave room", role: .destructive) {
                // Not waited for: without a connection the answer never comes and you'd be stuck here.
                Task { [session] in await session.leave() }
                onLeave()
            }
            Button("Stay", role: .cancel) {}
        } message: {
            Text(session.isHost ? "Everyone in the lobby will be sent back." : "You can only rejoin while the code is still open.")
        }
    }

    private var inviteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("INVITE CODE")
                .font(.caption).bold()
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.75))
            Text(room.code)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .tracking(4)
                .foregroundStyle(.white)
                .accessibilityLabel("Invite code \(room.code.map(String.init).joined(separator: " "))")
            if codeOpen, let closes = room.codeClosesAt {
                Text("Closes in \(Text(timerInterval: min(Date(), closes)...closes, countsDown: true))")
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.85))
            } else if !codeOpen {
                Text("Code closed. No new players can join.")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            if codeOpen {
            HStack(spacing: 10) {
                ShareLink(item: "Join my Brain Trace room! Open Play → Have a room code? and enter \(room.code).") {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Button {
                    UIPasteboard.general.string = room.code
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
            }
            .buttonStyle(BTSmallButtonStyle())
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(LinearGradient.btHero))
    }

    private func playerRow(_ player: RoomPlayer) -> some View {
        HStack(spacing: 12) {
            RoomAvatar(player: player, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.id == session.userID ? "\(player.name) (you)" : player.name)
                    .bold()
                    .foregroundStyle(Color.btInk)
                Text(player.isHost ? "Host" : "Player")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            Spacer()
            Label(player.ready ? "Ready" : "Not ready",
                  systemImage: player.ready ? "checkmark.circle.fill" : "circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(player.ready ? Color.btPrimary : Color.btMuted)
        }
        .accessibilityElement(children: .combine)
    }

    private var openSeatRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.badge.plus")
                .foregroundStyle(Color.btMuted)
                .frame(width: 40, height: 40)
                .background(Circle().stroke(Color.btMuted.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4])))
            Text("Open seat")
                .foregroundStyle(Color.btMuted)
            Spacer()
        }
    }
}

// MARK: - Match

private struct RoomMatchView: View {
    let session: RoomSession
    let room: QuizRoom
    let me: RoomPlayer
    let onExit: () -> Void

    /// Your answers, kept locally so the screen never waits for the network.
    @State private var answers: [Int] = []
    @State private var loaded = false
    @State private var selected: Int?
    @State private var feedback: (index: Int, choice: Int)?
    @State private var deadline = Date()
    @State private var hintQuestion: Question?
    @State private var showExit = false
    @State private var reportTarget: ReportTarget?

    private let letters = ["A", "B", "C", "D"]
    private var index: Int { answers.count }
    private var total: Int { room.questions.count }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    scoreboard

                    if let feedback, room.questions.indices.contains(feedback.index) {
                        feedbackSection(room.questions[feedback.index], choice: feedback.choice)
                    } else if room.questions.indices.contains(index) {
                        questionSection(room.questions[index])
                    } else {
                        allAnsweredSection
                    }
                }
                .btReadableWidth()
                .padding()
            }

            bottomButtons
                .padding()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Exit") { showExit = true }
                    .foregroundStyle(Color.btPrimary)
            }
        }
        .onAppear {
            guard !loaded else { return }
            answers = me.answers        // resume if you reopened the room
            loaded = true
        }
        // Each question gets its own timer; running out counts as no answer.
        // Waits for `loaded`, so a reopened room picks up the right question's timer.
        .task(id: "\(loaded)-\(index)-\(feedback == nil)") {
            guard loaded, feedback == nil, index < total else { return }
            deadline = QuestionDeadline.resume(code: room.code, userID: session.userID,
                                               index: index, seconds: room.secondsPerQuestion)
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
            if !Task.isCancelled && feedback == nil { submit(-1) }
        }
        .sheet(item: $reportTarget) { target in
            ReportQuestionSheet(target: target) { reportTarget = nil }
        }
        // The match can't go on forever: hand in what you have, so nobody waits for you.
        .task(id: room.matchEndsAt) {
            guard let ends = room.matchEndsAt else { return }
            try? await Task.sleep(for: .seconds(max(0, ends.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            QuestionDeadline.clear(code: room.code, userID: session.userID)
            if loaded { await session.finish(with: answers) } else { await session.finish() }
        }
        .sheet(item: $hintQuestion) { question in
            AICoachHintSheet(question: question, timerLine: "The clock keeps running") {
                hintQuestion = nil
            }
            .presentationDetents([.fraction(0.72), .large])
        }
        .alert("Leave the match?", isPresented: $showExit) {
            Button("Leave match", role: .destructive) {
                QuestionDeadline.clear(code: room.code, userID: session.userID)
                // Remembered here, and not waited for: without a connection you'd be stuck in the match.
                RoomSettler.add(room.code, userID: session.userID)
                Task { [session, answers] in await session.finish(with: answers) }
                onExit()
            }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text("Questions you haven't answered score zero.")
        }
    }

    // MARK: Pieces

    private var scoreboard: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(room.standings) { standing in
                    let isMe = standing.id == session.userID
                    Text("\(isMe ? "You" : standing.player.name) · \(standing.score)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isMe ? Color.btOnPrimary : Color.btPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(isMe ? Color.btPrimary : Color.btCardTint))
                }
            }
        }
    }

    private func header(number: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Question \(number) of \(total)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btMuted)
                Spacer()
                if feedback == nil {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let left = max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up)))
                        Text(clockText(left))
                            .font(.title3.monospacedDigit().weight(.semibold))
                            .foregroundStyle(left <= 5 ? Color.btDanger : Color.btInk)
                    }
                }
            }
            PracticeProgressBar(fraction: Double(number) / Double(max(total, 1)))
        }
    }

    private func questionSection(_ question: RoomQuestion) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            header(number: question.id + 1)
            VStack(alignment: .leading, spacing: 10) {
                PracticeTagChip(text: "\(room.subjectName.uppercased()) · \((Difficulty(rawValue: question.level) ?? .medium).title.uppercased())")
                Text(question.text)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.btInk)
            }
            .btCard()
            .btMascotOnTop()
            ForEach(question.options.indices, id: \.self) { i in
                Button { selected = i } label: {
                    PracticeOptionCard(letter: letter(i), text: question.options[i],
                                       look: selected == i ? .selected : .normal)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func feedbackSection(_ question: RoomQuestion, choice: Int) -> some View {
        let correct = choice == question.correctIndex
        return VStack(alignment: .leading, spacing: 14) {
            header(number: question.id + 1)
            Text(correct ? "Nicely reasoned" : (choice == -1 ? "Time ran out" : "Not quite"))
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text(question.text)
                .font(.headline)
                .foregroundStyle(Color.btInk)
            if choice >= 0 && !correct {
                PracticeOptionCard(letter: letter(choice), text: question.options[choice], look: .wrong)
            }
            PracticeOptionCard(letter: letter(question.correctIndex),
                               text: question.options[question.correctIndex], look: .correct)
            if !question.explanation.isEmpty {
                BTCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Why").bold().foregroundStyle(Color.btInk)
                        Text(question.explanation)
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                }
            }
            if !room.isAIQuiz {
            ReportQuestionButton {
                reportTarget = ReportTarget(question: ReviewQuestion(question),
                                            subject: room.subjectName,
                                            level: question.level,
                                            source: "Room \(room.code)", quizID: room.quizID)
            }
            }
        }
    }

    private var allAnsweredSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("All questions answered")
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text("See how everyone did.")
                .foregroundStyle(Color.btMuted)
        }
    }

    @ViewBuilder
    private var bottomButtons: some View {
        if feedback != nil {
            Button(index >= total ? "See results" : "Next question") { next() }
                .buttonStyle(BTPrimaryButtonStyle())
        } else if room.questions.indices.contains(index) {
            VStack(spacing: 12) {
                Button("Submit answer") { if let selected { submit(selected) } }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(selected == nil)
                    .opacity(selected == nil ? 0.5 : 1)
                Button("Ask AI Coach for a hint") {
                    hintQuestion = practiceQuestion(room.questions[index])
                }
                .buttonStyle(BTSecondaryButtonStyle())
            }
        } else {
            Button("See results") { Task { await session.finish() } }
                .buttonStyle(BTPrimaryButtonStyle())
        }
    }

    // MARK: Actions

    private func submit(_ choice: Int) {
        guard feedback == nil, index < total else { return }
        if room.questions.indices.contains(index) {
            GameEffects.answer(correct: choice == room.questions[index].correctIndex)   // A6
        }
        QuestionDeadline.clear(code: room.code, userID: session.userID)
        feedback = (index, choice)
        answers.append(choice)
        selected = nil
        hintQuestion = nil
        let snapshot = answers
        Task { await session.saveAnswers(snapshot) }
    }

    private func next() {
        feedback = nil
        if index >= total {
            Task { await session.finish() }
        }
    }

    private func letter(_ i: Int) -> String { i < letters.count ? letters[i] : "?" }

    /// The AI Coach hint sheet (Feature 8) works with practice questions.
    private func practiceQuestion(_ q: RoomQuestion) -> Question {
        Question(text: q.text, options: q.options, correctIndex: q.correctIndex,
                 explanation: q.explanation, hint: q.hint,
                 difficulty: Difficulty(rawValue: q.level) ?? .medium)
    }
}

// MARK: - Results

private struct RoomResultsView: View {
    let room: QuizRoom
    let userID: String
    let isFinal: Bool
    let tieBreaker: TieBreakerViewModel?
    /// The winner of your tie-breaker, if one decided first place.
    let tieWinner: TieBreakerSide?
    let onOpenTieBreaker: () -> Void
    let progress: RoomProgress?
    let rematch: RoomPlayer?
    let isMovingOn: Bool
    let rematchError: String?
    let onPlayAgain: () -> Void
    let onStopWaiting: () -> Void
    let onDone: () -> Void

    /// The room's places, with the tie-breaker's winner and bonus added.
    private var standings: [RoomStanding] {
        let places = room.standings
        let leaders = places.filter { $0.rank == 1 }
        guard let tieWinner, leaders.count == 2,
              let winner = leaders.first(where: { ($0.id == userID) == (tieWinner == .player) }) else { return places }
        let first = RoomStanding(player: winner.player, score: winner.score + TieBreakerRules.bonusPoints,
                                 correct: winner.correct, rank: 1)
        return [first] + places.filter { $0.id != winner.id }.map {
            $0.rank == 1 ? RoomStanding(player: $0.player, score: $0.score, correct: $0.correct, rank: 2) : $0
        }
    }
    private var mine: RoomStanding? { standings.first { $0.id == userID } }
    private var stillPlaying: [RoomPlayer] { room.players.filter { !$0.finished } }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        BTEyebrow(text: stillPlaying.isEmpty || room.isTimeUp ? "FINAL RESULTS" : "LIVE RESULTS")
                        Text(headline)
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text("Room \(room.code) · \(room.summary)")
                            .foregroundStyle(Color.btMuted)
                    }

                    if !isFinal && !stillPlaying.isEmpty {
                        BTCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("Waiting for \(stillPlaying.map(\.name).joined(separator: ", "))",
                                      systemImage: "hourglass")
                                    .foregroundStyle(Color.btInk)
                                Text("You don't have to wait. Your result is saved, and a win still counts if nobody passes you.")
                                    .font(.footnote)
                                    .foregroundStyle(Color.btMuted)
                                Button("Continue without waiting", action: onStopWaiting)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.btPrimary)
                            }
                        }
                    }

                    if let mine {
                        HStack(spacing: 12) {
                            stat("#\(mine.rank)", stillPlaying.isEmpty || room.isTimeUp ? "Your place" : "Place so far")
                            stat("\(mine.correct)/\(room.questions.count)", "Correct")
                            stat("\(mine.score)", "Points")
                        }
                    }

                    if let tieBreaker {
                        RoomTieBreakerCard(viewModel: tieBreaker, onOpen: onOpenTieBreaker)
                    }

                    if let progress {
                        RoomProgressCard(progress: progress)
                        if room.isUnranked {
                            Text("Player-made quizzes give no XP or badges. They still count towards your streak.")
                                .font(.caption)
                                .foregroundStyle(Color.btMuted)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        BTSectionTitle(text: "ROOM LEADERBOARD")
                        BTRowGroup {
                            ForEach(standings) { standing in
                                PlayerProfileButton(uid: standing.id, name: standing.player.name) {
                                HStack(spacing: 12) {
                                    Text("\(standing.rank)")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(Color.btMuted)
                                        .frame(width: 20)
                                    RoomAvatar(player: standing.player, size: 34)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(standing.id == userID ? "You" : standing.player.name)
                                            .bold()
                                            .foregroundStyle(Color.btInk)
                                        Text("\(standing.correct)/\(room.questions.count) correct"
                                             + (standing.player.finished ? "" : room.isTimeUp ? " · didn't finish" : " · still playing"))
                                            .font(.caption)
                                            .foregroundStyle(Color.btMuted)
                                    }
                                    Spacer()
                                    Text("\(standing.score)")
                                        .bold()
                                        .foregroundStyle(Color.btInk)
                                }
                                .accessibilityElement(children: .combine)
                                }
                            }
                        }
                        Text(tieWinner == nil ? "Equal points share a place."
                             : "Includes the +\(TieBreakerRules.bonusPoints) tie-breaker bonus. It counts for this match only, not the rankings.")
                            .font(.caption)
                            .foregroundStyle(Color.btMuted)
                    }

                    if let mine {
                        NavigationLink {
                            RoomReviewView(room: room, player: mine.player)
                        } label: {
                            BTListRow(icon: "list.bullet.rectangle", title: "Review all answers",
                                      subtitle: "Your answer, the correct one and why")
                        }
                        .buttonStyle(.plain)
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.btSurface))
                    }
                }
                .btReadableWidth()
                .padding()
            }

            VStack(spacing: 10) {
                if let rematchError {
                    Text(rematchError)
                        .font(.footnote)
                        .foregroundStyle(Color.btDanger)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if isFinal {
                    Button(action: onPlayAgain) {
                        if isMovingOn {
                            ProgressView().tint(.btActionInk)
                        } else if let rematch {
                            Text("Join \(rematch.name)'s next match")
                        } else {
                            Label("Play again", systemImage: "arrow.clockwise")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(isMovingOn)

                    Button("Done", action: onDone)
                        .buttonStyle(BTSecondaryButtonStyle())
                } else {
                    Button("Done", action: onDone)
                        .buttonStyle(BTPrimaryButtonStyle())
                }
            }
            .padding()
        }
        .confetti(trigger: isWin)
        .onChange(of: isWin, initial: true) { if isWin { GameEffects.celebrate() } }
    }

    /// A6: you finished first and nobody can catch you.
    private var isWin: Bool {
        guard isFinal, tieBreaker == nil, let mine else { return false }   // the tie-breaker celebrates itself
        return mine.rank == 1 && mine.score > 0 && room.players.count > 1
            && !room.canBeOvertaken(score: mine.score, by: userID)
    }

    private var headline: String {
        guard isFinal, let mine else { return "Nice work." }
        // Level on zero isn't a win for anyone.
        guard mine.score > 0 else { return "Every answer counts." }
        // Left early while others play on: only call it once nobody can catch you.
        if mine.rank == 1, room.canBeOvertaken(score: mine.score, by: userID) {
            return "In the lead so far."
        }
        let shared = standings.filter { $0.rank == mine.rank }.count > 1
        switch (mine.rank, shared) {
        case (1, false): return "A well-earned first."
        case (1, true):  return "Shared first place."
        default:         return "Every answer counts."
        }
    }

    private func stat(_ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text(caption)
                .font(.caption)
                .foregroundStyle(Color.btMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.btSurface))
    }
}

// MARK: - Progress earned (Feature 5)

/// What this match added to your level and streak.
struct RoomProgress {
    let experienceBefore: Int
    let experienceNow: Int
    let streak: Int

    var gained: Int { experienceNow - experienceBefore }
    var level: Int { ProgressCalculator.level(forExperience: experienceNow) }
    var leveledUp: Bool { level > ProgressCalculator.level(forExperience: experienceBefore) }

    /// 300 XP per level (same rule as ProgressCalculator).
    private static let experiencePerLevel = 300
    var intoLevel: Int { experienceNow % Self.experiencePerLevel }
    var toNextLevel: Int { Self.experiencePerLevel - intoLevel }
    var levelFraction: Double { Double(intoLevel) / Double(Self.experiencePerLevel) }
}

private struct RoomProgressCard: View {
    let progress: RoomProgress

    var body: some View {
        BTCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    BTSectionTitle(text: "PROGRESS EARNED")
                    Spacer()
                    Text("+\(progress.gained) XP")
                        .font(.headline)
                        .foregroundStyle(Color.btPrimary)
                }
                Text(progress.leveledUp ? "Level up! You reached level \(progress.level)."
                                        : "Level \(progress.level) · \(ProgressCalculator.levelTitle(for: progress.level))")
                    .bold()
                    .foregroundStyle(Color.btInk)
                ProgressView(value: progress.levelFraction)
                    .tint(Color.btPrimary)
                    .accessibilityLabel("Level progress")
                    .accessibilityValue("\(progress.intoLevel) of 300 XP")
                HStack {
                    Text("\(progress.toNextLevel) XP to level \(progress.level + 1)")
                    Spacer()
                    Label("\(progress.streak)-day streak", systemImage: "flame")
                }
                .font(.caption)
                .foregroundStyle(Color.btMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Tie Breaker card (Feature 9)

/// Shows where the tie-breaker stands and opens it again.
private struct RoomTieBreakerCard: View {
    @ObservedObject var viewModel: TieBreakerViewModel
    let onOpen: () -> Void

    var body: some View {
        BTCard {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: "equal.circle")
                    .bold()
                    .foregroundStyle(Color.btInk)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
                Button(buttonTitle, action: onOpen)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var name: String { viewModel.match.opponentName }

    private var title: String {
        switch viewModel.phase {
        case .offer:                  return "Tied for first with \(name)"
        case .question, .roundResult: return "Tie-breaker in progress"
        case .keptTie:                return "Shared first place with \(name)"
        case .finished:
            switch viewModel.outcome?.winner {
            case .player:   return "You won the tie-breaker"
            case .opponent: return "\(name) won the tie-breaker"
            case nil:       return "The tie-breaker ended level"
            }
        }
    }

    private var detail: String {
        switch viewModel.phase {
        case .offer:
            return "Play sudden death for +\(TieBreakerRules.bonusPoints) match points, or keep the shared place."
        case .question, .roundResult:
            return "Leaving the room now counts as a loss."
        case .keptTie:
            return viewModel.notice ?? "You kept the tie."
        case .finished:
            return viewModel.outcome?.decidedBy ?? ""
        }
    }

    private var buttonTitle: String {
        switch viewModel.phase {
        case .offer:                  return "Open the tie-breaker"
        case .question, .roundResult: return "Back to the tie-breaker"
        case .keptTie, .finished:     return "See the tie-breaker"
        }
    }
}

// MARK: - Review all answers

private struct RoomReviewView: View {
    let room: QuizRoom
    let player: RoomPlayer

    @State private var reportTarget: ReportTarget?

    private let letters = ["A", "B", "C", "D"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(room.questions) { question in
                    let choice = question.id < player.answers.count ? player.answers[question.id] : -1
                    let correct = choice == question.correctIndex
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Question \(question.id + 1)",
                              systemImage: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(correct ? Color.btPrimary : Color.bpRoseText)
                        Text(question.text)
                            .font(.headline)
                            .foregroundStyle(Color.btInk)
                        Text("Your answer: " + (choice >= 0 ? "\(letter(choice)). \(question.options[choice])" : "No answer"))
                            .font(.footnote)
                            .foregroundStyle(Color.btInk)
                        if !correct {
                            Text("Correct: \(letter(question.correctIndex)). \(question.options[question.correctIndex])")
                                .font(.footnote)
                                .foregroundStyle(Color.btInk)
                        }
                        if !question.explanation.isEmpty {
                            Text(question.explanation)
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }
                        if !room.isAIQuiz {
                        ReportQuestionButton {
                            reportTarget = ReportTarget(question: ReviewQuestion(question),
                                                        subject: room.subjectName,
                                                        level: question.level,
                                                        source: "Room \(room.code)", quizID: room.quizID)
                        }
                        .padding(.top, 2)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.btSurface))
                }
            }
            .btReadableWidth()
            .padding()
        }
        .background(BrainTraceBackground())
        .navigationTitle("Review answers")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $reportTarget) { target in
            ReportQuestionSheet(target: target) { reportTarget = nil }
        }
    }

    private func letter(_ i: Int) -> String { i < letters.count ? letters[i] : "?" }
}

// MARK: - Small pieces

/// A player's chosen avatar, or their initials.
private struct RoomAvatar: View {
    let player: RoomPlayer
    var size: CGFloat = 40

    var body: some View {
        if let avatar = player.avatar {
            AvatarView(style: avatar, size: size)
        } else {
            Text(PlayerStore.initials(of: player.name))
                .font(.system(size: size * 0.34, weight: .semibold))
                .foregroundStyle(Color.btPrimary)
                .frame(width: size, height: size)
                .background(Color.btCardTint, in: Circle())
        }
    }
}

private struct RoomGoneView: View {
    let onDone: () -> Void

    var body: some View {
        RoomMessageView(icon: "door.left.hand.closed", title: "This room is closed",
                        message: "The host closed the room, or you left it.", onDone: onDone)
    }
}

private struct RoomMessageView: View {
    let icon: String
    let title: String
    let message: String
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundStyle(Color.btPrimary)
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.btMuted)
            Spacer()
            Button("Done", action: onDone)
                .buttonStyle(BTPrimaryButtonStyle())
        }
        .padding()
    }
}
