//
//  CreateRoomView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: 04 · Create quiz room · 01 / Configure room
struct CreateRoomView: View {
    @Environment(\.dismiss) private var dismiss

    /// `true` only when presented modally; as a tab root or pushed screen Back is enough.
    var showsCancel = false

    @State private var capacity = 4
    @State private var ceilingLevel: Double = 4
    @State private var inviteOnly = true

    private let capacities = [2, 3, 4, 8, 16]

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Make room for ideas")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("You’re the host. Set the tone.")
                                .foregroundStyle(Color.btMuted)
                        }

                        // Subject + Match length (two rows in one card)
                        BTCard {
                            VStack(spacing: 14) {
                                row(icon: "square.on.square",
                                    title: "Subject",
                                    subtitle: "AI-generated reasoning questions",
                                    trailing: "Logic")
                                Divider().background(Color.btPrimary.opacity(0.1))
                                row(icon: "checklist",
                                    title: "Match length",
                                    subtitle: "About 5 minutes",
                                    trailing: "10 questions")
                            }
                        }

                        // Room size tiles
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Room size")
                                .font(.title3).bold()
                                .foregroundStyle(Color.btInk)
                            HStack(spacing: 8) {
                                ForEach(capacities, id: \.self) { size in
                                    capacityTile(size)
                                }
                            }
                            Text("Minimum 2 · Best with 2–4 · Scale up to 16")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }

                        // Difficulty ceiling card
                        BTCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Difficulty ceiling").bold()
                                        .foregroundStyle(Color.btInk)
                                    Spacer()
                                    Text("Level \(Int(ceilingLevel))")
                                        .bold()
                                        .foregroundStyle(Color.btPrimary)
                                }
                                Slider(value: $ceilingLevel, in: 1...5, step: 1)
                                    .tint(Color.btPrimary)
                                HStack {
                                    Text("Foundation")
                                    Spacer()
                                    Text("Advanced")
                                }
                                .font(.caption)
                                .foregroundStyle(Color.btMuted)
                                Text("Levels 2–4")
                                    .font(.caption)
                                    .foregroundStyle(Color.btMuted)
                            }
                        }

                        // Invite only
                        BTCard {
                            Toggle(isOn: $inviteOnly) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Invite only").bold()
                                        .foregroundStyle(Color.btInk)
                                    Text("Anyone with your code can join.")
                                        .font(.footnote)
                                        .foregroundStyle(Color.btMuted)
                                }
                            }
                            .tint(Color.btPrimary)
                        }

                        Text("30 seconds per question · Hints cost no points")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                    .padding()
                }

                VStack(spacing: 12) {
                    Button {
                        // TODO: Generate with AI (AI Question Generator is Feature 6)
                    } label: {
                        Text("Generate with AI")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())

                    Button {
                        // TODO: go to RoomLobbyView (next page)
                    } label: {
                        Text("Create room")
                    }
                    .buttonStyle(BTSecondaryButtonStyle())
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
            if showsCancel {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Color.btPrimary)
                }
            }
        }
    }

    private func row(icon: String, title: String, subtitle: String, trailing: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.btPrimary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                    .foregroundStyle(Color.btInk)
                Text(subtitle).font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            Spacer()
            Text(trailing).bold()
                .foregroundStyle(Color.btPrimary)
        }
    }

    private func capacityTile(_ size: Int) -> some View {
        let isOn = capacity == size
        return Button {
            capacity = size
        } label: {
            Text("\(size)")
                .font(.headline)
                .foregroundStyle(isOn ? .white : Color.btInk)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isOn ? Color.btPrimary : Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isOn ? Color.clear : Color.btPrimary.opacity(0.15),
                                lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { CreateRoomView() }
}
