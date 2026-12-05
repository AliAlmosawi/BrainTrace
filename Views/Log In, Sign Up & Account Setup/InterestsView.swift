//
//  InterestsView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Sign up · 03 / Set interests & limits → Dashboard (Setup · Step 2 of 2)
struct InterestsView: View {
    @State private var selected: Set<String> = []   // not stored anywhere
    @State private var startLevel: Double = 2
    @State private var ceilingLevel: Double = 4

    private let subjects = ["Logic", "Science", "History", "Tech"]
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("YOUR LEARNING · STEP 2 OF 2")
                        .font(.caption).bold()

                    Text("Follow your curiosity")
                        .font(.largeTitle).bold()
                    Text("Choose your interests. Set your comfort zone.")

                    // Subject grid: tap to select / unselect
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(subjects, id: \.self) { subject in
                            Button {
                                if selected.contains(subject) {
                                    selected.remove(subject)
                                } else {
                                    selected.insert(subject)
                                }
                            } label: {
                                HStack {
                                    Text(subject)
                                    if selected.contains(subject) {
                                        Image(systemName: "checkmark")
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(selected.contains(subject) ? .accentColor : .gray)
                        }
                    }
                    .controlSize(.large)

                    // Difficulty card
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Adaptive, within your limits").bold()

                        Text("Starting level: Level \(Int(startLevel))")
                        Slider(value: $startLevel, in: 1...5, step: 1)

                        Text("Challenge ceiling: Level \(Int(ceilingLevel))")
                        Slider(value: $ceilingLevel, in: 1...5, step: 1)

                        HStack {
                            Text("Foundation")
                            Spacer()
                            Text("Advanced")
                        }
                        .font(.caption)

                        Text("AI adapts within levels \(Int(startLevel))–\(Int(ceilingLevel)).")
                            .font(.footnote)
                    }
                    .padding()
                    .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                    // Inclusion card
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Room for every learner").bold()
                        Text("Hints and unranked practice are always available. Your pace is valid. SDG 4 + 10.")
                            .font(.footnote)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                }
                .padding()
            }

            VStack {
                Button {
                    // TODO: go to the Dashboard (Feature 2)
                } label: {
                    Text("Let’s start learning").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Skip") {
                    // TODO: go to the Dashboard (Feature 2)
                }
            }
        }
    }
}

#Preview {
    InterestsView()
}
