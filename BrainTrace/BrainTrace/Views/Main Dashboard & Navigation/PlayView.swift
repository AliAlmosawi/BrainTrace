//
//  PlayView.swift
//  BrainTrace
//
//  Play tab — Figma 03 · "Play · Choose a path".
//  Integration hub: links every play mode that exists so far.
//  Feature 2 (Main Dashboard & Navigation) owns the final design of this screen.
//
//  Built so far:      Bot practice + AI Practice Match (Feature 8), Create room (Feature 3)
//                     Create a quiz (Feature 12)
//  Not built yet:     Quick play, Join room (Feature 3), AI-curated subjects (Feature 6)
//

import SwiftUI

struct PlayView: View {
    @State private var practiceEntry: PracticeFlowView.Entry?
    @State private var showCreateRoom = false
    @State private var showQuizCreator = false
    @State private var roomCode = ""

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

                // Join with a code (Feature 3 · not built yet)
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "HAVE A ROOM CODE?")
                    TextField("BT7K2P", text: $roomCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .btTextFieldStyle()
                    Button("Join room") {}
                        .buttonStyle(BTPrimaryButtonStyle())
                        .disabled(true)
                        .opacity(0.5)
                    Text("Joining a room arrives with the ready lobby (Feature 3).")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }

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
    }
}

extension PracticeFlowView.Entry: Identifiable {
    var id: Self { self }
}

#Preview {
    NavigationStack { PlayView() }
        .previewEnvironment()
}
