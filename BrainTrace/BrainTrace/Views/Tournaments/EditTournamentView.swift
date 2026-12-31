//
//  EditTournamentView.swift
//  BrainTrace
//
//  Feature 13 · Tournament Hosting (Ali Almawlani).
//  Integration: admins can change a tournament's details until it starts
//  (before, only capacity and questions could change after creating it).
//  Dec 2026: same look as the New tournament screen (choice buttons for format,
//  difficulty, start time and length; timings under "More options").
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
    @State private var showMore = false
    @State private var errorMessage: String?
    @State private var hasLoaded = false

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Group size shown as one of the New tournament formats.
    private var format: Binding<FormatPreset> {
        Binding(get: { FormatPreset.allCases.first { $0.groupSize == groupSize } ?? .classic },
                set: { groupSize = $0.groupSize })
    }

    /// The matching difficulty preset, or nil when the levels are a custom range.
    private var level: Binding<LevelPreset?> {
        Binding(get: { LevelPreset.allCases.first { $0.range == minLevel...maxLevel } },
                set: { if let preset = $0 { minLevel = preset.range.lowerBound; maxLevel = preset.range.upperBound } })
    }

    /// 15 / 30 / 60, plus the saved length if it was something else.
    private var durationChoices: [Int] {
        Array(Set([15, 30, 60, durationMinutes])).sorted()
    }

    var body: some View {
        Form {
            nameSection
            formatSection
            levelSection
            whenSection
            moreSection
            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Color.btDanger)
                }
                .listRowBackground(Color.btSurface)
            }
        }
        .btListStyle()
        .tint(.btTealText)
        .navigationTitle("Edit details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .disabled(trimmedTitle.isEmpty)
            }
        }
        .onAppear(perform: load)
    }

    // MARK: Sections

    private var nameSection: some View {
        Section {
            TextField("Title", text: $title)
            TextField("Short description (optional)", text: $summary, axis: .vertical)
                .lineLimit(2...4)
        } header: {
            Text("Name")
        } footer: {
            if trimmedTitle.isEmpty {
                Text("Give the tournament a title.")
                    .foregroundStyle(Color.btDanger)
            }
        }
        .listRowBackground(Color.btSurface)
    }

    private var formatSection: some View {
        Section("Format") {
            // 1-on-1 only for now; an older tournament keeps its own group size until changed.
            ChoiceGrid(items: FormatPreset.offered.contains(format.wrappedValue) ? FormatPreset.offered
                                : FormatPreset.offered + [format.wrappedValue],
                       selection: format, columns: 1) { preset in
                ChoiceLabel(title: preset.title, detail: preset.shortTitle, icon: preset.icon)
            }
        }
        .listRowBackground(Color.btSurface)
    }

    private var levelSection: some View {
        Section {
            ChoiceGrid(items: LevelPreset.allCases, selection: level, columns: 4) { preset in
                ChoiceLabel(title: preset.title, detail: preset.detail)
            }
        } header: {
            Text("Difficulty")
        } footer: {
            if level.wrappedValue == nil {
                Text("Currently \(Tournament.levelText(minLevel, maxLevel)). Pick one to change it.")
            }
        }
        .listRowBackground(Color.btSurface)
    }

    private var whenSection: some View {
        Section {
            DatePicker("Starts", selection: $startsAt, in: Date()...)
            // Quick ways to move the start, same choices as New tournament.
            HStack(spacing: 6) {
                ForEach(StartPreset.available.filter { $0 != .custom }) { preset in
                    Button {
                        startsAt = preset.date()
                    } label: {
                        VStack(spacing: 2) {
                            Text(preset.title)
                                .btFont(size: 13, weight: .semibold)
                            Text(preset.timeText)
                                .btFont(size: 11)
                                .opacity(0.85)
                        }
                        .foregroundStyle(Color.btTealText)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.btMintFill))
                    }
                    .buttonStyle(.plain)
                }
            }
            Picker("Open for", selection: $durationMinutes) {
                ForEach(durationChoices, id: \.self) { minutes in
                    Text(minutes == 60 ? "1 hour" : "\(minutes) min").tag(minutes)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("When")
        } footer: {
            Text("Open for: how long players have to get going once it starts. Players who joined keep their place, and the lobby opens 5 minutes before the start.")
        }
        .listRowBackground(Color.btSurface)
    }

    private var moreSection: some View {
        Section {
            DisclosureGroup("More options", isExpanded: $showMore) {
                Stepper("\(questionsPerRound.counted("question")) per round", value: $questionsPerRound, in: 1...15)
                Stepper("\(secondsPerQuestion) seconds per question",
                        value: $secondsPerQuestion, in: 10...120, step: 5)
            }
        }
        .listRowBackground(Color.btSurface)
    }

    // MARK: Load and save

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

#Preview {
    NavigationStack { EditTournamentView(tournamentID: UUID()) }
        .previewEnvironment()
}
