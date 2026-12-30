//
//  EditTournamentView.swift
//  BrainTrace
//
//  Feature 13 · Tournament Hosting (Ali Almawlani).
//  Integration: admins can change a tournament's details until it starts
//  (before, only capacity and questions could change after creating it).
//

import SwiftUI

struct EditTournamentView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var summary = ""
    @State private var startsAt = Date()
    @State private var durationMinutes = 30
    @State private var minLevel = 1
    @State private var maxLevel = 4
    @State private var groupSize = 4
    @State private var questionsPerRound = 5
    @State private var secondsPerQuestion = 30
    @State private var errorMessage: String?
    @State private var hasLoaded = false

    var body: some View {
        Form {
            Section("Tournament") {
                TextField("Title", text: $title)
                TextField("Short description", text: $summary, axis: .vertical)
                    .lineLimit(2...4)
            }
            .listRowBackground(Color.btSurface)

            Section("Format · knockout") {
                Picker("Players per group", selection: $groupSize) {
                    Text("1 v 1").tag(2)
                    Text("3").tag(3)
                    Text("4").tag(4)
                }
                .pickerStyle(.segmented)
                Stepper("\(questionsPerRound) questions per round", value: $questionsPerRound, in: 1...15)
                Stepper("\(secondsPerQuestion) seconds per question", value: $secondsPerQuestion, in: 10...120, step: 5)
            }
            .listRowBackground(Color.btSurface)

            Section("Difficulty") {
                Stepper("Lowest level: \(minLevel)", value: $minLevel, in: 1...maxLevel)
                Stepper("Highest level: \(maxLevel)", value: $maxLevel, in: minLevel...4)
            }
            .listRowBackground(Color.btSurface)

            Section {
                DatePicker("Starts", selection: $startsAt, in: Date()...)
                Stepper("Window: \(durationMinutes) minutes", value: $durationMinutes, in: 5...180, step: 5)
            } header: {
                Text("Schedule")
            } footer: {
                Text("Players who joined keep their place. The lobby opens 5 minutes before the start.")
            }
            .listRowBackground(Color.btSurface)

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(Color.btDanger)
                }
                .listRowBackground(Color.btSurface)
            }
        }
        .btListStyle()
        .navigationTitle("Edit details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !hasLoaded, let t = store.tournament(tournamentID) else { return }
        hasLoaded = true
        title = t.title
        summary = t.summary
        startsAt = max(t.startsAt, Date())
        durationMinutes = t.durationMinutes
        minLevel = t.minLevel
        maxLevel = t.maxLevel
        groupSize = t.groupSize
        questionsPerRound = t.questionsPerRound
        secondsPerQuestion = t.secondsPerQuestion
    }

    private func save() {
        guard let t = store.tournament(tournamentID) else { return }
        do {
            try store.updateDetails(of: t, title: title, summary: summary, startsAt: startsAt,
                                    durationMinutes: durationMinutes, minLevel: minLevel, maxLevel: maxLevel,
                                    groupSize: groupSize, questionsPerRound: questionsPerRound,
                                    secondsPerQuestion: secondsPerQuestion)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
