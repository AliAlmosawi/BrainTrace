//
//  PlayView.swift
//  BrainTrace
//
//  Play tab — Figma 03 · "Play · Choose a path".
//  Integration hub: links every play mode that exists so far.
//  Feature 2 (Main Dashboard & Navigation) owns the final design of this screen.
//
//  Built so far:      Practice + Guided practice (Feature 8), Create room and
//                     Join room (Feature 3), Create a quiz (Feature 12), Quick play (Feature 2)
//

import SwiftUI

struct PlayView: View {
    @State private var practiceEntry: PracticeFlowView.Entry?
    @State private var showCreateRoom = false
    @State private var showQuizCreator = false
    @State private var roomCode = ""

    // Join room (Feature 3 · Sayed Ali)
    @Environment(AuthService.self) private var auth
    @Environment(PlayerStore.self) private var player
    @State private var isJoining = false
    @State private var joinError: String?
    @State private var openRoom: RoomEntry?
    @Environment(AppState.self) private var appState
    @FocusState private var codeFocused: Bool
    // A tournament invite code (Feature 4) opens that tournament.
    @Environment(TournamentStore.self) private var tournaments
    @State private var openTournament: UUID?

    // Quick play (Feature 2 · Huzaifa)
    @State private var isMatching = false
    @State private var quickPlayError: String?

    private var codeIsComplete: Bool { RoomService.normalize(roomCode).count == 6 }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 0) {
            BTPageHeader(eyebrow: "BETTER TOGETHER", title: "A challenge for every kind of curious.")
            VStack(alignment: .leading, spacing: 20) {

                // Solo practice (Feature 8 · Ali Hubail)
                Button { practiceEntry = .botPractice } label: {
                    BTRowGroup {
                        BTListRow(icon: "dumbbell", title: "Practice",
                                  subtitle: "Solo rounds that adapt to your level")
                    }
                }
                .buttonStyle(.plain)

                // Find your next match
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "FIND YOUR NEXT MATCH")
                    // Quick play (Feature 2 · Huzaifa): joins a public room near your level, or opens one.
                    BTRowGroup {
                        Button { quickPlay() } label: {
                            HStack {
                                BTListRow(icon: "bolt", title: "Quick play",
                                          subtitle: isMatching ? "Finding players…"
                                                               : "Join a public room near your level")
                                if isMatching { ProgressView() }
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(isMatching)
                    }
                    if let quickPlayError {
                        BTErrorText(message: quickPlayError)
                    } else {
                        Text("If nobody is waiting, a new public room opens and the next player joins you.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                }
                .animation(.snappy, value: quickPlayError)

                // Bring your people (Feature 3 · Sayed Ali, Feature 12 · Ali Hubail)
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "BRING YOUR PEOPLE")
                    BTRowGroup {
                        Button { showCreateRoom = true } label: {
                            BTListRow(icon: "person.3", title: "Create a room",
                                      subtitle: "Create a room and share the code.")
                        }
                        .buttonStyle(.plain)
                        Divider()
                        Button { showQuizCreator = true } label: {
                            BTListRow(icon: "square.and.pencil", title: "Create a quiz",
                                      subtitle: "Write your own questions")
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Join with a code (Feature 3 · Sayed Ali)
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "HAVE A ROOM CODE?")
                    // Shown above the field so the keyboard and tab bar can't hide it.
                    if let joinError {
                        BTErrorText(message: joinError)
                    }
                    TextField("BT7K2P", text: $roomCode)
                        .id("roomCode")
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .btTextFieldStyle()
                        .focused($codeFocused)
                        .submitLabel(.join)
                        .onSubmit { if codeIsComplete && !isJoining { joinRoom() } }   // Return → join
                        .onChange(of: roomCode) {
                            joinError = nil
                            // Codes are 6 letters/numbers: stop there.
                            let code = RoomService.normalize(roomCode)
                            if code.count > 6 { roomCode = String(code.prefix(6)) }
                        }
                    Button {
                        joinRoom()
                    } label: {
                        if isJoining {
                            ProgressView().tint(.btActionInk)
                        } else {
                            Text("Join room")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(!codeIsComplete || isJoining)
                    .opacity(codeIsComplete ? 1 : 0.5)
                    Text("Ask the host for their 6-character room or tournament code.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
                .animation(.snappy, value: joinError)

                // Guided practice (Feature 8 · Ali Hubail)
                BTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Guided practice")
                            .font(.headline)
                            .foregroundStyle(Color.btInk)
                        Text("A hint on every question · unranked")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                        Button("Start") { practiceEntry = .guidedPractice }
                            .buttonStyle(BTPrimaryButtonStyle())
                        Text("Your pace. No pressure. No ranking changes.")
                            .font(.caption)
                            .foregroundStyle(Color.btMuted)
                    }
                }
            }
            .btReadableWidth()
            .padding(.horizontal)
            .padding(.bottom)
            }
        }
        .ignoresSafeArea(edges: .top)
        // Typing a code: bring the code box (and Join button) above the keyboard and tab bar.
        .onChange(of: codeFocused) {
            guard codeFocused else { return }
            withAnimation { proxy.scrollTo("roomCode", anchor: .center) }
        }
        }
        .background(BrainTraceBackground())
        .toolbar(.hidden, for: .navigationBar)              // the sea header shows the app name
        .task { SubjectSettings.shared.startListening() }   // admin-closed subjects (Feature 15)
        // Dashboard "Join room": jump straight to the code box.
        // Dashboard "Quick play": start matching straight away.
        .onChange(of: appState.startQuickPlay, initial: true) {
            guard appState.startQuickPlay else { return }
            appState.startQuickPlay = false
            quickPlay()
        }
        .onChange(of: appState.focusRoomCode, initial: true) {
            guard appState.focusRoomCode else { return }
            appState.focusRoomCode = false
            Task {
                try? await Task.sleep(for: .milliseconds(350))   // let the tab switch finish
                codeFocused = true
            }
        }
        .navigationDestination(isPresented: $showCreateRoom) { CreateRoomView(showsCancel: false) }
        .navigationDestination(isPresented: $showQuizCreator) { QuizCreatorFlow() }   // Feature 12 · Ali Hubail
        .navigationDestination(item: $openTournament) { id in TournamentDetailView(id: id) }   // Feature 4
        .fullScreenCover(item: $practiceEntry) { entry in
            PracticeFlowView(entry: entry)
        }
        // Let go of the code box first, or the keyboard comes back when the match is over.
        .onChange(of: openRoom) { if openRoom != nil { codeFocused = false } }
        .fullScreenCover(item: $openRoom) { entry in
            if let uid = auth.user?.uid {
                RoomFlowView(code: entry.code, userID: uid)
            }
        }
    }

    /// Quick play: finds or opens a public room, then opens its lobby.
    private func quickPlay() {
        guard !isMatching else { return }      // Home's button can ask again while it's searching
        guard let uid = auth.user?.uid else {
            quickPlayError = RoomError.notSignedIn.localizedDescription
            return
        }
        // A subject from the player's interests (any open one if none match).
        let open = QuizSubject.allCases.filter { SubjectSettings.shared.isOpen($0) && RoomService.hasQuestions(for: $0) }
        let liked = open.filter { subject in player.settings.interests.contains { $0.caseInsensitiveCompare(subject.rawValue) == .orderedSame } }
        guard let subject = liked.randomElement() ?? open.randomElement() else {
            quickPlayError = "Quick play is paused: an admin has closed every subject for now."
            return
        }
        quickPlayError = nil
        isMatching = true
        Task {
            defer { isMatching = false }
            do {
                let match = try await QuickPlayService.findMatch(userID: uid, name: player.displayName,
                                                                 avatar: player.settings.avatar,
                                                                 ceiling: player.settings.ceilingLevel,
                                                                 subject: subject,
                                                                 isOpen: { SubjectSettings.shared.isOpen($0) })
                openRoom = RoomEntry(code: match.code)
            } catch {
                quickPlayError = RoomError(error).localizedDescription
            }
        }
    }

    /// Joins the room's lobby in Firestore, then opens it.
    private func joinRoom() {
        guard let uid = auth.user?.uid else {
            joinError = RoomError.notSignedIn.localizedDescription
            return
        }
        joinError = nil
        codeFocused = false
        let typed = RoomService.normalize(roomCode)
        if let tournament = tournaments.tournaments.first(where: { $0.inviteCode == typed && !$0.isCancelled }) {
            roomCode = ""
            openTournament = tournament.id
            return
        }
        isJoining = true
        Task {
            defer { isJoining = false }
            do {
                let code = try await RoomService.join(code: roomCode, userID: uid,
                                                      name: player.displayName,
                                                      avatar: player.settings.avatar)
                roomCode = ""
                openRoom = RoomEntry(code: code)
            } catch {
                joinError = RoomError(error).localizedDescription
            }
        }
    }
}

extension PracticeFlowView.Entry: Identifiable {
    var id: Self { self }
}

#Preview {
    NavigationStack { PlayView() }
        .previewEnvironment()
}
