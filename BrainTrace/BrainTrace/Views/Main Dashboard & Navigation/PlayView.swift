//
//  PlayView.swift
//  BrainTrace
//
//  Play tab — Figma 03 · "Play · Choose a path".
//  Integration hub: links every play mode that exists so far.
//  Feature 2 (Main Dashboard & Navigation) owns the final design of this screen.
//
//  Built so far:      Bot practice + AI Practice Match (Feature 8), Create room and
//                     Join room (Feature 3), Create a quiz (Feature 12)
//  Not built yet:     Quick play, AI-curated subjects (Feature 6)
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

    private var codeIsComplete: Bool { RoomService.normalize(roomCode).count == 6 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    BTEyebrow(text: "BETTER TOGETHER")
                    Text("A challenge for every kind of curious.")
                        .font(.title).bold()
                        .foregroundStyle(Color.btInk)
                }

                // Solo practice (Feature 8 · Ali Hubail)
                Button { practiceEntry = .botPractice } label: {
                    BTRowGroup {
                        BTListRow(icon: "dumbbell", title: "Bot practice",
                                  subtitle: "Solo rounds · Your pace, no pressure")
                    }
                }
                .buttonStyle(.plain)

                // Find your next match
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "FIND YOUR NEXT MATCH")
                    BTRowGroup {
                        BTListRow(icon: "bolt", title: "Quick play",
                                  subtitle: "Matched to your level. Usually under 15s.",
                                  lockReason: "Coming soon · matchmaking isn't built yet")
                    }
                }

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
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .btTextFieldStyle()
                        .onChange(of: roomCode) { joinError = nil }
                    Button {
                        joinRoom()
                    } label: {
                        if isJoining {
                            ProgressView().tint(.white)
                        } else {
                            Text("Join room")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(!codeIsComplete || isJoining)
                    .opacity(codeIsComplete ? 1 : 0.5)
                    Text("Ask the host for their 6-character code.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
                .animation(.snappy, value: joinError)

                // AI Practice Match (Feature 8 · Ali Hubail)
                BTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("AI Practice Match")
                            .font(.headline)
                            .foregroundStyle(Color.btInk)
                        Text("Unranked · Hints · No timer")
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
            .padding()
        }
        .background(BrainTraceBackground())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .navigationDestination(isPresented: $showCreateRoom) { CreateRoomView(showsCancel: false) }
        .navigationDestination(isPresented: $showQuizCreator) { QuizCreatorFlow() }   // Feature 12 · Ali Hubail
        .fullScreenCover(item: $practiceEntry) { entry in
            PracticeFlowView(entry: entry)
        }
        .fullScreenCover(item: $openRoom) { entry in
            if let uid = auth.user?.uid {
                RoomFlowView(code: entry.code, userID: uid)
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
