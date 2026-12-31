//
//  TournamentDetailView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

import SwiftUI

struct TournamentDetailView: View {
    let id: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo
    @Environment(\.dismiss) private var dismiss

    /// Admin view comes from the Firebase account (or the demo switch in Testing mode).
    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    @State private var showLeaveConfirm = false
    @State private var showCancelConfirm = false
    @State private var showFinishConfirm = false
    @State private var showPlay = false
    @State private var showResults = false
    @State private var showEditDetails = false
    @State private var showBracket = false
    @State private var errorMessage: String?

    private var tournament: Tournament? { store.tournament(id) }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: { dismiss() })

                if let t = tournament {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(t.title)
                                    .btFont(size: 30, weight: .semibold)
                                    .foregroundColor(.btInk)
                                Text(t.scheduleLine)
                                    .font(.subheadline)
                                    .foregroundColor(.btMuted)
                            }
                            .padding(.top, 8)

                            if isAdmin {
                                adminContent(t)
                            } else {
                                playerContent(t)
                            }

                            if appState.mode == .testing {
                                DemoSimulatedPlayers(tournament: t)   // DEMO ONLY: remove with DemoMode.swift
                                DemoTimeControls(tournament: t)   // DEMO ONLY: remove with DemoMode.swift
                            }
                        }
                        .btReadableWidth()
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                        .padding(.bottom, 110)
                    }
                    .scrollDismissesKeyboard(.interactively)
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .hostsTournaments()          // admins: starts the tournament and moves rounds on
        .fullScreenCover(isPresented: $showPlay) {
            PlaySessionView(tournamentID: id)
        }
        .navigationDestination(isPresented: $showResults) {
            ResultsDashboardView(tournamentID: id)
        }
        .navigationDestination(isPresented: $showEditDetails) {
            EditTournamentView(tournamentID: id)
        }
        .navigationDestination(isPresented: $showBracket) {
            BracketView(tournamentID: id)
        }
        .onAppear {
            if let t = tournament { TournamentHistory.recordIfFinished(t, store: store, player: PlayerStore.shared) }
        }
        .announcesNewBadges()      // Feature 10: e.g. a badge for the tournament win
        .alert("Leave the tournament?", isPresented: $showLeaveConfirm) {
            Button("Leave tournament", role: .destructive) {
                if let t = tournament { store.leave(t) }
            }
            Button("Stay in tournament", role: .cancel) {}
        } message: {
            Text("You'll give up your place. You can rejoin while places are open.")
        }
        .alert("Cancel this tournament?", isPresented: $showCancelConfirm) {
            Button("Confirm cancellation", role: .destructive) {
                if let t = tournament { store.cancel(t) }
            }
            Button("Keep tournament", role: .cancel) {}
        } message: {
            Text("Everyone who joined will see a notice the next time they open the app.")
        }
        .alert("Finish the tournament now?", isPresented: $showFinishConfirm) {
            Button("Finish now", role: .destructive) {
                if let t = tournament { store.finishNow(t) }
            }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text("The current round is scored as it stands and the standings become final. If the final hasn't started, nobody is named champion.")
        }
        .alert(
            "Something went wrong",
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

    // MARK: Player view

    private func playerContent(_ t: Tournament) -> some View {
        // Refreshes every second so buttons change when the lobby opens or a round starts.
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let phase = t.phase(at: context.date)
            let status = store.status(in: t, at: context.date)
            let info = statusInfo(t, status: status, phase: phase)

            VStack(alignment: .leading, spacing: 16) {
                card(fill: .btMintFill) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: info.icon)
                            .btFont(size: 22)
                            .foregroundColor(.btTealText)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(info.title)
                                .btFont(size: 15, weight: .semibold)
                                .foregroundColor(.btInk)
                            Text(info.subtitle)
                                .btFont(size: 12)
                                .foregroundColor(.btMuted)
                        }
                    }
                }

                Text(t.featuredSummary)
                    .btFont(size: 14)
                    .foregroundColor(.btMuted)
                    .fixedSize(horizontal: false, vertical: true)

                card {
                    VStack(alignment: .leading, spacing: 14) {
                        detailRow("person.3", t.groupSize == 2 ? "1-on-1 knockout" : "Random groups of \(t.groupSize)",
                                  "The top player in each group goes through.")
                        detailRow("checklist", "\(t.questionsPerRound.counted("question")) a round · \(t.secondsPerQuestion)s each",
                                  "Up to 100 points a question; faster right answers score more.")
                        detailRow("trophy", "Final standings: 1st, 2nd, 3rd…",
                                  "Players knocked out later place higher.")
                        detailRow("slider.horizontal.3", "\(t.levelText) · \(t.subject)",
                                  "Multiple choice, true/false, fill in the blank and more.")
                    }
                }

                actions(t, status: status, phase: phase)
            }
        }
    }

    private func statusInfo(_ t: Tournament, status: BracketStatus,
                            phase: TournamentPhase) -> (icon: String, title: String, subtitle: String) {
        if phase == .cancelled { return ("xmark.circle", "This tournament was cancelled", "No scores will be recorded.") }
        if t.neverStarted() {
            return ("clock.badge.xmark", "This tournament didn't start",
                    "It needs at least \(Tournament.minimumPlayers) players, and someone in the app at the time. No scores were recorded.")
        }
        switch status {
        case .finished(let place):
            let you = store.standings(for: t).first(where: \.isYou)
            let isChampion = t.championID != nil && t.championID == store.currentUserID
            return ("trophy", isChampion ? "You won this tournament!" : (you?.resultText ?? "Finished"),
                    "You finished \(you?.placeText ?? ordinal(place)) of \(t.bracketPlayerIDs.count). See the final standings.")
        case .eliminated(let round, _):
            let you = store.standings(for: t).first(where: \.isYou)
            return ("flag", "Eliminated in \(t.roundName(round).lowercased())",
                    "You share \(you?.placeText ?? "–") of \(t.bracketPlayerIDs.count). Follow the bracket to see who wins.")
        case .upcoming(let round, _), .playing(let round, _), .waitingForGroup(let round, _), .advanced(let round):
            return ("play.circle", "You're in \(t.roundName(round).lowercased())", "Open the tournament to play your group.")
        case .waitingForDraw:
            if phase == .live {
                return t.participantCount < Tournament.minimumPlayers
                    ? ("person.2.slash", "Not enough players", "At least \(Tournament.minimumPlayers) players are needed, and only you joined.")
                    : ("shuffle", "Starting now", "The groups are being drawn. Head to the lobby.")
            }
            return ("checkmark.circle", "You're on the list",
                    "\(t.participantCount) of \(t.capacity) places filled · Entry is free")
        case .removed:
            return ("person.crop.circle.badge.xmark", "You were removed", "The organiser took you off the list.")
        case .notInDraw:
            return ("clock", "You missed the draw", "Groups were drawn before you joined.")
        case .notJoined:
            if phase == .ended {
                return ("flag.checkered", "This tournament has finished", "\(t.bracketPlayerIDs.count) learners took part.")
            }
            if t.hasStarted || phase == .live { return ("clock", "Already started", "Joining closed when the groups were drawn.") }
            if t.isFull { return ("person.2", "This tournament is full", "Check back for other tournaments.") }
            return ("person.2", "Places are open", "\(t.participantCount) of \(t.capacity) places filled · Entry is free")
        }
    }

    @ViewBuilder
    private func actions(_ t: Tournament, status: BracketStatus, phase: TournamentPhase) -> some View {
        if phase == .cancelled || t.neverStarted() {
            EmptyView()
        } else {
            switch status {
            case .notJoined, .removed, .notInDraw:
                if !t.hasStarted && (phase == .upcoming || phase == .lobbyOpen) {
                    if case .removed = status {
                        disabledBar("Removed by the organiser")
                    } else if t.isFull {
                        disabledBar("Tournament full")
                    } else {
                        Button("Join tournament") {
                            do { try store.join(t) } catch { errorMessage = error.localizedDescription }
                        }
                        .buttonStyle(BTButtonStyle())
                    }
                } else if t.isComplete {
                    primary("See results") { showResults = true }
                } else if t.hasStarted {
                    primary("Watch the bracket") { showBracket = true }
                } else {
                    disabledBar("Joining closed")
                }
            case .waitingForDraw:
                if t.questions.isEmpty {
                    disabledBar("Waiting for the organiser to add questions")
                } else if phase == .lobbyOpen || phase == .live {
                    primary("Enter lobby") { showPlay = true }
                } else {
                    disabledBar(t.lobbyOpensText)
                }
                Button("Leave tournament") { showLeaveConfirm = true }
                    .btFont(size: 14, weight: .medium)
                    .foregroundColor(.btTealText)
                    .frame(maxWidth: .infinity)
            case .playing(let round, _):
                primary(Date() < round.closesAt ? "Play \(t.roundName(round).lowercased())" : "Open tournament") { showPlay = true }
                secondary("View bracket") { showBracket = true }
            case .upcoming, .waitingForGroup, .advanced:
                primary("Open tournament") { showPlay = true }
                secondary("View bracket") { showBracket = true }
            case .eliminated:
                primary("See your result") { showPlay = true }
                secondary("View bracket") { showBracket = true }
            case .finished:
                primary("View final standings") { showPlay = true }
                secondary("Results and charts") { showResults = true }
            }
        }
    }

    // MARK: Admin view

    @ViewBuilder
    private func adminContent(_ t: Tournament) -> some View {
        let phase = t.currentPhase
        let joined = store.joinedPlayerIDs(in: t).count

        heroCard {
            VStack(alignment: .leading, spacing: 8) {
                BadgePill(text: t.phaseLabel.uppercased(), style: .mint)
                Text(phase == .cancelled ? "This tournament was cancelled"
                     : t.hasStarted ? "\(t.bracketPlayerIDs.count.counted("player")) in the bracket"
                     : phase == .ended ? "Ended without starting"
                     : joined == 0 ? "Ready for the first learner"
                     : "\(joined) of \(t.capacity) places filled")
                    .btFont(size: 20, weight: .semibold)
                    .foregroundColor(.white)
                Group {
                    Text(t.scheduleLine)
                    Text("\(t.formatLine) · \(t.questionsPerRound.counted("question")) a round · \(t.questionCount) in the pool")
                }
                .btFont(size: 12)
                .foregroundColor(.white.opacity(0.75))
            }
        }

        if phase != .cancelled {
            hostControls(t)
        }

        if t.hasStarted {
            Button { showBracket = true } label: {
                linkRow(icon: "square.grid.3x3.topleft.filled", title: "Bracket",
                        subtitle: "Every round, group and live score")
            }
            .buttonStyle(.plain)
        }

        NavigationLink {
            TournamentPlayersView(tournamentID: t.id)
        } label: {
            linkRow(icon: "person.3", title: "Players · \(t.hasStarted ? t.bracketPlayerIDs.count : joined)",
                    subtitle: t.hasStarted ? "Who's still in, who was knocked out" : "See who joined, remove someone")
        }
        .buttonStyle(.plain)

        NavigationLink {
            QuestionManagerView(tournamentID: t.id)
        } label: {
            linkRow(icon: "list.bullet.rectangle",
                    title: "Questions · \(t.questionCount)",
                    subtitle: store.canEditQuestions(t) ? "Add, import, edit or reorder · 5 question types"
                        : phase == .cancelled ? "Locked · the tournament was cancelled"
                        : "Locked · the tournament has ended")
        }
        .buttonStyle(.plain)

        // Details and places (Feature 13): only before the groups are drawn.
        if (phase == .upcoming || phase == .lobbyOpen) && !t.hasStarted {
            Button { showEditDetails = true } label: {
                linkRow(icon: "pencil", title: "Edit details",
                        subtitle: "Title, start time, group size, questions per round")
            }
            .buttonStyle(.plain)

            CapacityEditor(tournament: t, isEnabled: true) { message in
                errorMessage = message
            }
        }

        if t.isComplete || (t.hasStarted && phase != .cancelled) {
            NavigationLink {
                ResultsDashboardView(tournamentID: t.id)
            } label: {
                linkRow(icon: "chart.bar", title: t.isComplete ? "Results and charts" : "Standings so far",
                        subtitle: "Podium, places and the hardest questions")
            }
            .buttonStyle(.plain)
        }

        card(fill: .btMintFill) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Invite code · \(t.inviteCode)")
                    .btFont(size: 16, weight: .semibold)
                    .foregroundColor(.btInk)
                Text("Friends enter it under Play → Have a room code? to open this tournament.")
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
            }
        }

        if phase == .cancelled {
            Text("This tournament has been cancelled.")
                .btFont(size: 14)
                .foregroundColor(.btMuted)
        } else if phase != .ended {
            Button(role: .destructive) {
                showCancelConfirm = true
            } label: {
                Text("Cancel tournament")
                    .btFont(size: 16, weight: .semibold)
                    .foregroundStyle(Color.btDanger)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(
                        Capsule().fill(Color.white)
                            .overlay(Capsule().stroke(Color.btDanger.opacity(0.35), lineWidth: 1))
                    )
            }
            .buttonStyle(.plain)
        }
    }

    /// Start / end round / finish, with what's happening right now.
    private func hostControls(_ t: Tournament) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            VStack(alignment: .leading, spacing: 12) {
                Text("HOST CONTROLS")
                    .btFont(size: 10, weight: .bold)
                    .foregroundColor(.btTealText)

                if t.isComplete {
                    let top = store.standings(for: t).prefix(3)
                    Text(t.championID.map { "🏆 Champion: \(store.name(of: $0))" } ?? "Ended before the final · no champion")
                        .btFont(size: 17, weight: .semibold)
                        .foregroundColor(.btInk)
                    ForEach(Array(t.championID == nil ? top : top.dropFirst())) { s in
                        Text("\(s.placeText): \(s.name)")
                            .btFont(size: 13)
                            .foregroundColor(.btMuted)
                    }
                } else if !t.hasStarted {
                    let joined = store.joinedPlayerIDs(in: t).count
                    let rounds = t.roundsNeeded(for: joined)
                    let needed = rounds * t.questionsPerRound
                    Text(joined == 0 ? "No players yet"
                         : joined < Tournament.minimumPlayers ? "1 player · needs at least \(Tournament.minimumPlayers)"
                         : "\(joined) player\(joined == 1 ? "" : "s") → \(rounds) round\(rounds == 1 ? "" : "s")")
                        .btFont(size: 17, weight: .semibold)
                        .foregroundColor(.btInk)
                    Text(t.currentPhase == .ended ? "The start time passed without a draw."
                         : "Groups are drawn at random and it starts by itself at \(t.startTimeText) once \(Tournament.minimumPlayers) players have joined. You don't have to be there: a player's app can start it too.")
                        .btFont(size: 12)
                        .foregroundColor(.btMuted)
                    if t.questionCount < needed {
                        Label("Add \(needed - t.questionCount) more question\(needed - t.questionCount == 1 ? "" : "s") so every round gets fresh ones (\(needed) needed).",
                              systemImage: "exclamationmark.triangle")
                            .btFont(size: 12)
                            .foregroundColor(.btWarmText)
                    }
                    Button("Start now · draw groups") {
                        do { try store.startTournament(t) } catch { errorMessage = error.localizedDescription }
                    }
                    .buttonStyle(BTButtonStyle())
                    .disabled(joined < Tournament.minimumPlayers || t.questions.isEmpty || t.currentPhase == .ended)
                    .opacity(joined < Tournament.minimumPlayers || t.questions.isEmpty || t.currentPhase == .ended ? 0.5 : 1)
                } else if let round = t.openRound {
                    let finished = round.playerIDs.filter { store.score(of: $0, in: round, of: t).isFinished }.count
                    Text("\(t.roundName(round)) · \(round.groups.count) group\(round.groups.count == 1 ? "" : "s")")
                        .btFont(size: 17, weight: .semibold)
                        .foregroundColor(.btInk)
                    Text(now < round.startedAt
                         ? "Starts in \(clockText(Int(round.startedAt.timeIntervalSince(now).rounded(.up))))"
                         : "\(finished) of \(round.playerIDs.count) finished · closes in \(clockText(max(0, Int(round.closesAt.timeIntervalSince(now)))))")
                        .btFont(size: 12)
                        .monospacedDigit()
                        .foregroundColor(.btMuted)
                    Text("Rounds close by themselves when everyone has finished or time is up, then the winners are drawn into the next round.")
                        .btFont(size: 11)
                        .foregroundColor(.btMuted)
                    Button(round.isFinal ? "End the final now" : "End round now · advance winners") {
                        store.closeRound(t)
                    }
                    .buttonStyle(BTButtonStyle())
                    .disabled(now < round.startedAt)
                }

                if t.hasStarted && !t.isComplete {
                    Button("Finish tournament now") { showFinishConfirm = true }
                        .buttonStyle(BTButtonStyle(kind: .secondary))
                }
            }
            .btCard()
        }
    }

    // MARK: Helpers

    private func card<Content: View>(fill: Color = .btSurface, @ViewBuilder _ content: () -> Content) -> some View {
        content().btCard(fill: fill)
    }

    private func heroCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content().btHeroCard(radius: 20)
    }

    private func linkRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.btTealText)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.btMintFill))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .btFont(size: 15, weight: .semibold)
                    .foregroundColor(.btInk)
                Text(subtitle)
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .btFont(size: 13, weight: .semibold)
                .foregroundColor(.btTealText)
        }
        .btCard()
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(BTButtonStyle())
    }

    private func secondary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(BTButtonStyle(kind: .secondary))
    }

    private func detailRow(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.btTealText)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.btMintFill))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .btFont(size: 14, weight: .semibold)
                    .foregroundColor(.btInk)
                Text(subtitle)
                    .btFont(size: 12)
                    .foregroundColor(.btMuted)
            }
            Spacer(minLength: 0)
        }
    }

    private func disabledBar(_ text: String) -> some View {
        Text(text)
            .btFont(size: 16, weight: .semibold)
            .foregroundColor(.btMuted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.btInk.opacity(0.06)))
    }
}

struct CapacityEditor: View {
    let tournament: Tournament
    let isEnabled: Bool
    let onError: (String) -> Void

    @Environment(TournamentStore.self) private var store
    @State private var text = ""
    @FocusState private var isFocused: Bool

    /// Places can never drop below the number of learners who already joined.
    private var minimum: Int { max(1, tournament.participantCount) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Places available")
                .btFont(size: 16, weight: .semibold)
                .foregroundColor(.btInk)

            HStack(spacing: 12) {
                stepButton("minus", disabled: tournament.capacity <= minimum) {
                    set(tournament.capacity - 1)
                }

                TextField("Places", text: $text)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .btFont(size: 22, weight: .semibold)
                    .focused($isFocused)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.btMintFill.opacity(0.6)))

                stepButton("plus", disabled: tournament.capacity >= Tournament.maxCapacity) {
                    set(tournament.capacity + 1)
                }
            }

            HStack(spacing: 8) {
                quick("−10", -10)
                quick("+10", 10)
                quick("+50", 50)
            }

            Text("\(max(0, tournament.capacity - tournament.participantCount)) places open. Up to \(Tournament.maxCapacity), and can't go below the \(tournament.participantCount) learners who have joined.")
                .btFont(size: 12)
                .foregroundColor(.btMuted)
        }
        .btCard()
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.6)
        .onAppear { text = String(tournament.capacity) }
        .onChange(of: tournament.capacity) { text = String(tournament.capacity) }
        .onChange(of: text) {
            let digits = String(text.filter(\.isNumber).prefix(3))   // numbers only, max 256
            if digits != text { text = digits }
        }
        .onChange(of: isFocused) {
            if !isFocused { apply() }      // typed number is applied when you tap Done
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isFocused = false }
            }
        }
    }

    private func apply() {
        guard let value = Int(text), value != tournament.capacity else {
            text = String(tournament.capacity)      // empty or unchanged: restore
            return
        }
        set(value)
        text = String(store.tournament(tournament.id)?.capacity ?? tournament.capacity)
    }

    private func set(_ value: Int) {
        do { try store.setCapacity(value, for: tournament) }
        catch { onError(error.localizedDescription) }
    }

    private func stepButton(_ icon: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .btFont(size: 16, weight: .bold)
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.btButtonGreen))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
    }

    private func quick(_ title: String, _ delta: Int) -> some View {
        let blocked = delta < 0 ? tournament.capacity <= minimum : tournament.capacity >= Tournament.maxCapacity
        return Button {
            // quick buttons stop at the minimum and at the maximum
            set(min(Tournament.maxCapacity, max(minimum, tournament.capacity + delta)))
        } label: {
            Text(title)
                .btFont(size: 13, weight: .semibold)
                .foregroundColor(.btTealText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.btMintFill))
        }
        .buttonStyle(.plain)
        .disabled(blocked)
        .opacity(blocked ? 0.35 : 1)
    }
}
