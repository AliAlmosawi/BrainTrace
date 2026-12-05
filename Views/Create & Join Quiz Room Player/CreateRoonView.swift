//
//  CreateRoonView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: 04 · Create quiz room · 01 / Configure room
struct CreateRoomView: View {
    @Environment(\.dismiss) private var dismiss   // lets Cancel go back one page
    @State private var capacity = 4               // only lives while this page is open
    @State private var ceilingLevel: Double = 4   // not stored anywhere
    @State private var inviteOnly = true

    private let capacities = [2, 3, 4, 8, 16]

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("Make room for ideas")
                        .font(.largeTitle).bold()
                    Text("You’re the host. Set the tone.")

                    // Subject + Match length (two rows in one card)
                    VStack(spacing: 16) {
                        HStack {
                            Image(systemName: "square.on.square")
                            VStack(alignment: .leading) {
                                Text("Subject").bold()
                                Text("AI-generated reasoning questions").font(.footnote)
                            }
                            Spacer()
                            Text("Logic").bold()
                        }
                        HStack {
                            Image(systemName: "checklist")
                            VStack(alignment: .leading) {
                                Text("Match length").bold()
                                Text("About 5 minutes").font(.footnote)
                            }
                            Spacer()
                            Text("10 questions").bold()
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                    // Room size tiles
                    Text("Room size").font(.title3)
                    HStack(spacing: 8) {
                        ForEach(capacities, id: \.self) { size in
                            Button {
                                capacity = size
                            } label: {
                                Text("\(size)").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(capacity == size ? .accentColor : .gray)
                        }
                    }
                    .controlSize(.large)
                    Text("Minimum 2 · Best with 2–4 · Scale up to 16")
                        .font(.footnote)

                    // Difficulty ceiling card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Difficulty ceiling").bold()
                            Spacer()
                            Text("Level \(Int(ceilingLevel))").bold()
                        }
                        Slider(value: $ceilingLevel, in: 1...5, step: 1)
                        HStack {
                            Text("Foundation")
                            Spacer()
                            Text("Advanced")
                        }
                        .font(.caption)
                        Text("Levels 2–4").font(.caption)
                    }
                    .padding()
                    .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                    // Invite only (only partly visible in the design, so this is my guess)
                    Toggle(isOn: $inviteOnly) {
                        VStack(alignment: .leading) {
                            Text("Invite only").bold()
                            Text("Anyone with your code can join.")
                                .font(.footnote)
                        }
                    }

                    Text("30 seconds per question · Hints cost no points")
                        .font(.footnote)
                }
                .padding()
            }

            VStack(spacing: 12) {
                Button {
                    // TODO: Generate with AI (AI Question Generator is Feature 6)
                } label: {
                    Text("Generate with AI").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    // TODO: go to RoomLobbyView (next page)
                } label: {
                    Text("Create room").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Cancel") { dismiss() }
            }
        }
    }
}

#Preview {
    NavigationStack { CreateRoomView() }   // preview only, so the top bar shows
}
