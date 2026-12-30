//
//  NewTournamentView.swift
//  BrainTrace
//
//  Admin: create a tournament (Feature 13 · Tournament management).
//  Integration (Sprint 3): replaces the sample tournaments, so every tournament
//  in the app was created by a real admin. Questions are added afterwards in
//  the existing Question manager on the tournament's page.
//

import SwiftUI

struct NewTournamentView: View {
    /// Called with the new tournament's id so the list can open it.
    var onCreated: (UUID) -> Void = { _ in }

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var summary = ""
    @State private var sdgNumber = 4
    @State private var topic = ""
    @State private var subject: QuizSubject = .logic
    @State private var minLevel = 1
    @State private var maxLevel = 3
    @State private var secondsPerQuestion = 30
    @State private var capacity = 50
    @State private var startsAt = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
    @State private var durationMinutes = 15

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canCreate: Bool { !trimmedTitle.isEmpty && startsAt > Date() }

    var body: some View {
        NavigationStack {
            Form {
                Section("About") {
                    TextField("Title", text: $title)
                    TextField("Short description", text: $summary, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("Topic, e.g. Education access", text: $topic)
                    Stepper("SDG \(sdgNumber)", value: $sdgNumber, in: 1...17)
                    Picker("Subject", selection: $subject) {
                        ForEach(QuizSubject.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                .listRowBackground(Color.btSurface)

                Section("Difficulty") {
                    Stepper("Lowest level: \(minLevel)", value: $minLevel, in: 1...maxLevel)
                    Stepper("Highest level: \(maxLevel)", value: $maxLevel, in: minLevel...4)   // the game has levels 1–4
                    Stepper("\(secondsPerQuestion) seconds per question",
                            value: $secondsPerQuestion, in: 10...120, step: 5)
                }
                .listRowBackground(Color.btSurface)

                Section("Schedule") {
                    DatePicker("Starts", selection: $startsAt, in: Date()...)
                    Stepper("Lasts \(durationMinutes) minutes", value: $durationMinutes, in: 5...180, step: 5)
                    Stepper("\(capacity) places", value: $capacity, in: 1...100_000, step: 10)
                }
                .listRowBackground(Color.btSurface)

                Section {
                    Text("You'll add the questions on the next screen. Players can join straight away; the lobby opens 5 minutes before the start.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
                .listRowBackground(Color.btSurface)
            }
            .btListStyle()
            .navigationTitle("New tournament")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create", action: create)
                        .disabled(!canCreate)
                }
            }
        }
    }

    private func create() {
        let trimmedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let tournament = Tournament(
            title: trimmedTitle,
            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
            sdg: "SDG \(sdgNumber)",
            topic: trimmedTopic.isEmpty ? subject.rawValue : trimmedTopic,
            subject: subject.rawValue,
            minLevel: minLevel,
            maxLevel: maxLevel,
            secondsPerQuestion: secondsPerQuestion,
            capacity: capacity,
            participantCount: 0,
            startsAt: startsAt,
            durationMinutes: durationMinutes,
            inviteCode: Self.makeInviteCode()
        )
        store.add(tournament)
        dismiss()
        onCreated(tournament.id)
    }

    /// e.g. "BT7K2P" (no 0/O or 1/I, so it's easy to read out loud).
    private static func makeInviteCode() -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return "BT" + String((0..<4).map { _ in characters.randomElement() ?? "A" })
    }
}

#Preview {
    NewTournamentView()
        .previewEnvironment()
}
