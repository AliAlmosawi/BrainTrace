//
//  TournamentDetailView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

import SwiftUI
import Combine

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
    @State private var showPlay = false
    @State private var showResults = false
    @State private var showEditDetails = false
    @State private var errorMessage: String?

    private var tournament: Tournament? { store.tournament(id) }

    /// Feature 4: once the tournament has ended, a first place is saved as a win.
    private func settleWin() {
        guard let t = tournament, t.currentPhase == .ended, store.attempt(for: t.id).isFinished else { return }
        let results = store.results(for: t)
        guard let you = results.you, you.rank == 1 else { return }
        PlayerStore.shared.settleTournament(id: t.id, won: true,
                                            shared: results.standings.filter { $0.rank == 1 }.count > 1)
    }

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
                                DemoTimeControls(tournament: t)   // DEMO ONLY: remove with DemoMode.swift
                            }
                        }
                        .btReadableWidth()
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                        .padding(.bottom, 110)      // was 24
                    }
                    .scrollDismissesKeyboard(.interactively)   // new
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showPlay) {
            PlaySessionView(tournamentID: id)
        }
        .navigationDestination(isPresented: $showResults) {
            ResultsDashboardView(tournamentID: id)
        }
        .navigationDestination(isPresented: $showEditDetails) {
            EditTournamentView(tournamentID: id)
        }
        .onAppear(perform: settleWin)
        .announcesNewBadges()      // Feature 10: e.g. a badge for the tournament win
        .alert("Leave the tournament?", isPresented: $showLeaveConfirm) {   // centred (dialogs were anchored at the top)
            Button("Leave tournament", role: .destructive) {
                if let t = tournament { store.leave(t) }
            }
            Button("Stay in tournament", role: .cancel) {}
        } message: {
            Text("You'll give up your place. You can rejoin while places are open.")
        }
        .alert("Cancel this tournament?", isPresented: $showCancelConfirm) {   // centred (dialogs were anchored at the top)
            Button("Confirm cancellation", role: .destructive) {
                if let t = tournament { store.cancel(t) }
            }
            Button("Keep tournament", role: .cancel) {}
        } message: {
            Text("Everyone who joined will see a notice the next time they open the app.")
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
        let joined = store.isJoined(t)
        let attempt = store.attempt(for: t.id)

        // Refreshes every second so buttons change when the lobby opens or the tournament starts.
        return TimelineView(.periodic(from: .now, by: 1)) { context in
            let phase = t.phase(at: context.date)
            let info = statusInfo(t, joined: joined, attempt: attempt, phase: phase)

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
                        detailRow("checklist", "\(t.questionCount) questions · ~\(t.durationMinutes) minutes", t.subject)
                        detailRow("timer", "\(t.secondsPerQuestion) seconds per question", "Unanswered questions score zero.")
                        detailRow("slider.horizontal.3", "Levels \(t.minLevel)–\(t.maxLevel)", "Your ceiling stays in place.")
                        detailRow("scalemass", "Fair final standings", "Equal scores share a place.")
                    }
                }

                actions(t, joined: joined, attempt: attempt, phase: phase)
            }
        }
    }

    private func statusInfo(_ t: Tournament, joined: Bool, attempt: Attempt,
                            phase: TournamentPhase) -> (icon: String, title: String, subtitle: String) {
        switch phase {
        case .cancelled:
            return ("xmark.circle", "This tournament was cancelled", "No scores will be recorded.")
        case .ended:
            if joined && attempt.isFinished {
                return ("checkmark.circle",
                        "You finished with \(attempt.correctCount(in: t.questions)) of \(t.questionCount) correct",
                        "Your results are ready.")
            }
            return ("flag.checkered", "This tournament has finished", "\(t.participantCount) learners took part.")
        case .live:
            if joined { return ("play.circle", "The tournament is live", "Jump in and answer at your own pace.") }
            return ("clock", "Already started", "Joining closed when the tournament began.")
        default:
            if joined {
                return ("checkmark.circle", "You're on the list",
                        "\(t.participantCount) of \(t.capacity) places filled · Entry is free")
            }
            if t.isFull { return ("person.2", "This tournament is full", "Check back for other tournaments.") }
            return ("person.2", "Places are open",
                    "\(t.participantCount) of \(t.capacity) places filled · Entry is free")
        }
    }

    @ViewBuilder
    private func actions(_ t: Tournament, joined: Bool, attempt: Attempt, phase: TournamentPhase) -> some View {
        if phase == .cancelled {
            EmptyView()
        } else if phase == .ended {
            if joined && attempt.isFinished {
                primary("View results") { showPlay = true }
            } else {
                // Didn't take part, or didn't finish in time: the results are still public.
                primary("See results") { showResults = true }
            }
        } else if !joined {
            if phase == .live {
                disabledBar("Joining closed")
            } else if t.isFull {
                disabledBar("Tournament full")
            } else {
                Button("Join tournament") {
                    do { try store.join(t) } catch { errorMessage = error.localizedDescription }
                }
                .buttonStyle(BTButtonStyle())
            }
        } else if attempt.isFinished {
            primary("View results") { showPlay = true }
        } else {
            if t.questions.isEmpty {
                disabledBar("Waiting for the organiser to add questions")
            } else if phase == .lobbyOpen {
                primary("Enter lobby") { showPlay = true }
            } else if phase == .live {
                primary(attempt.answers.isEmpty ? "Start playing" : "Continue playing") { showPlay = true }
            } else {
                disabledBar(t.lobbyOpensText)
            }

            Button("Leave tournament") { showLeaveConfirm = true }
                .btFont(size: 14, weight: .medium)
                .foregroundColor(.btTealText)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: Admin view

    @ViewBuilder
    private func adminContent(_ t: Tournament) -> some View {
        let phase = t.currentPhase

        heroCard {
            VStack(alignment: .leading, spacing: 8) {
                BadgePill(text: t.phaseLabel.uppercased(), style: .mint)
                Text(phase == .cancelled ? "This tournament was cancelled"
                     : phase == .ended ? "\(t.participantCount) learner\(t.participantCount == 1 ? "" : "s") took part"
                     : t.participantCount == 0 ? "Ready for the first learner"
                     : "\(t.participantCount) of \(t.capacity) places filled")
                    .btFont(size: 20, weight: .semibold)
                    .foregroundColor(.white)
                Group {
                    Text(t.scheduleLine)
                    Text("\(t.subject) · Levels \(t.minLevel)–\(t.maxLevel) · \(t.questionCount) questions")
                }
                .btFont(size: 12)
                .foregroundColor(.white.opacity(0.75))
            }
        }
        // Details (Feature 13): only before the tournament starts.
        if phase == .upcoming || phase == .lobbyOpen {
            Button { showEditDetails = true } label: {
                linkRow(icon: "pencil", title: "Edit details",
                        subtitle: "Title, description, start time, length and levels")
            }
            .buttonStyle(.plain)
        }

        // Capacity
        
        CapacityEditor(tournament: t, isEnabled: phase != .ended && phase != .cancelled) { message in
            errorMessage = message
        }

        // Questions
        NavigationLink {
            QuestionManagerView(tournamentID: t.id)
        } label: {
            linkRow(icon: "list.bullet.rectangle",
                    title: "Questions · \(t.questionCount)",
                    subtitle: store.canEditQuestions(t) ? "Add, edit, delete or reorder"
                        : phase == .cancelled ? "Locked · the tournament was cancelled"
                        : "Locked once the tournament starts")
        }
        .buttonStyle(.plain)

        // Results
        if phase == .ended {
            NavigationLink {
                ResultsDashboardView(tournamentID: t.id)
            } label: {
                linkRow(icon: "chart.bar", title: "Results and charts", subtitle: "See how learners did")
            }
            .buttonStyle(.plain)
        } else {
            card {
                Text(phase == .cancelled ? "No results: the tournament was cancelled."
                                         : "Results and charts appear once the tournament ends.")
                    .btFont(size: 13)
                    .foregroundColor(.btMuted)
            }
        }

        // Invite code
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
            Button("Cancel tournament") { showCancelConfirm = true }
                .buttonStyle(BTButtonStyle(kind: .secondary))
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

                stepButton("plus", disabled: tournament.capacity >= 100_000) {
                    set(tournament.capacity + 1)
                }
            }

            HStack(spacing: 8) {
                quick("−10", -10)
                quick("+10", 10)
                quick("+50", 50)
            }

            Text("\(max(0, tournament.capacity - tournament.participantCount)) places open. Can't go below the \(tournament.participantCount) learners who have joined.")
                .btFont(size: 12)
                .foregroundColor(.btMuted)
        }
        .btCard()
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.6)
        .onAppear { text = String(tournament.capacity) }
        .onChange(of: tournament.capacity) { text = String(tournament.capacity) }
        .onChange(of: text) {
            let digits = String(text.filter(\.isNumber).prefix(6))   // numbers only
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
        let blocked = delta < 0 && tournament.capacity <= minimum
        return Button {
            set(max(minimum, tournament.capacity + delta))   // quick buttons stop at the minimum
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
