//
//  InterestsView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Sign up · 03 / Set interests & limits → Dashboard (Setup · Step 2 of 2)
struct InterestsView: View {
    @Environment(AuthService.self) private var auth
    @Environment(PlayerStore.self) private var player
    @State private var selected: Set<String> = ["Logic", "Science", "Tech"]
    @State private var startLevel: Double = 2
    @State private var ceilingLevel: Double = 4

    private let subjects: [(name: String, icon: String)] = [
        ("Logic",   "puzzlepiece"),
        ("Science", "atom"),
        ("History", "building.columns"),
        ("Tech",    "cpu")
    ]
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        BTEyebrow(text: "YOUR LEARNING · STEP 2 OF 2")

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Follow your curiosity")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("Choose your interests. Set your comfort zone.")
                                .foregroundStyle(Color.btMuted)
                        }

                        // Progress indicator (step 2 of 2)
                        HStack(spacing: 6) {
                            Capsule().fill(Color.btPrimary).frame(height: 4)
                            Capsule().fill(Color.btPrimary).frame(height: 4)
                        }
                        .padding(.vertical, 4)

                        // Subject grid
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(subjects, id: \.name) { subject in
                                subjectTile(name: subject.name, icon: subject.icon)
                            }
                        }

                        // Difficulty card
                        BTCard {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("Adaptive, within your limits")
                                    .bold()
                                    .foregroundStyle(Color.btInk)

                                levelRow(title: "Starting level", value: $startLevel)
                                levelRow(title: "Challenge ceiling", value: $ceilingLevel)

                                HStack {
                                    Text("Foundation")
                                    Spacer()
                                    Text("Advanced")
                                }
                                .font(.caption)
                                .foregroundStyle(Color.btMuted)

                                Text("AI adapts within levels \(Int(startLevel))–\(Int(ceilingLevel)).")
                                    .font(.footnote)
                                    .foregroundStyle(Color.btMuted)
                            }
                        }

                        // Inclusion card
                        BTCard {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "heart")
                                    .foregroundStyle(Color.btPrimary)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Room for every learner")
                                        .bold()
                                        .foregroundStyle(Color.btInk)
                                    Text("Hints and unranked practice are always available. Your pace is valid. SDG 4 + 10.")
                                        .font(.footnote)
                                        .foregroundStyle(Color.btMuted)
                                }
                            }
                        }
                    }
                    .btReadableWidth()
                    .padding()
                }

                VStack {
                    Button {
                        // Integration: save interests and limits to the player's account
                        player.settings.interests = subjects.map(\.name).filter { selected.contains($0) }
                        player.settings.startingLevel = Int(startLevel)
                        player.settings.ceilingLevel = max(Int(ceilingLevel), Int(startLevel))
                        auth.finishOnboarding()   // RootView switches to Home
                    } label: {
                        Text("Let’s start learning")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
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
            ToolbarItem(placement: .topBarTrailing) {
                Button("Skip") {
                    auth.finishOnboarding()   // RootView switches to Home
                }
                .foregroundStyle(Color.btPrimary)
            }
        }
    }

    private func subjectTile(name: String, icon: String) -> some View {
        let isOn = selected.contains(name)
        return Button {
            if isOn { selected.remove(name) } else { selected.insert(name) }
        } label: {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(Color.btPrimary)
                Text(name)
                    .foregroundStyle(Color.btInk)
                Spacer()
                if isOn {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.btPrimary)
                        .font(.footnote.bold())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.btSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isOn ? Color.btPrimary : Color.btPrimary.opacity(0.15),
                            lineWidth: isOn ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func levelRow(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundStyle(Color.btInk)
                Spacer()
                Text("Level \(Int(value.wrappedValue))")
                    .bold()
                    .foregroundStyle(Color.btPrimary)
            }
            Slider(value: value, in: 1...4, step: 1)
                .tint(Color.btPrimary)
        }
    }
}

#Preview {
    NavigationStack { InterestsView() }
        .previewEnvironment()
}
