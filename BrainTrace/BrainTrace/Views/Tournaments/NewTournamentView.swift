//
//  NewTournamentView.swift
//  BrainTrace
//
//  Admin: create a tournament (Feature 13 · Tournament management).
//  Quick setup (Dec 2026): replaces the old long form. The admin picks from a few
//  ready-made choices (subject, format, difficulty, start, length, places); every
//  choice has a sensible default, so a tournament can be made in a couple of taps.
//  Admins can write their own questions here (any of the 5 types), or tap "Generate
//  questions" to have the AI write some and keep the ones they like
//  (GenerateQuestionsView). Places can
//  be typed or picked, from 2 up to 256. Questions can still be edited on the
//  tournament page afterwards.
//

import SwiftUI

struct NewTournamentView: View {
    /// Called with the new tournament's id so the list can open it.
    var onCreated: (UUID) -> Void = { _ in }

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    // Quick choices
    @State private var title = ""
    @State private var subject: SubjectChoice = .logic
    @State private var otherTopic = ""         // typed when the subject is "Others"
    @State private var format: FormatPreset = .duels
    @State private var level: LevelPreset = .mixed
    @State private var start: StartPreset = .inOneHour
    @State private var customStart = Calendar.current.date(byAdding: .hour, value: 2, to: Date()) ?? Date()
    @State private var durationMinutes = 30
    @State private var capacity = 32
    @State private var showAskAI = false
    @FocusState private var isTypingPlaces: Bool

    // Questions the admin writes here, before the tournament exists
    @State private var customQuestions: [TournamentQuestion] = []
    @State private var editingQuestion: TournamentQuestion?

    // More options (start from the chosen format; only change when opened)
    @State private var showMore = false
    @State private var summary = ""
    @State private var topic = ""
    @State private var sdgNumber = 0          // 0 = none
    @State private var questionsPerRound = 5
    @State private var secondsPerQuestion = 30

    private var trimmedOtherTopic: String { otherTopic.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// "Logic", or the typed topic for "Others" (e.g. "Football").
    private var subjectName: String {
        subject == .others ? (trimmedOtherTopic.isEmpty ? "Others" : trimmedOtherTopic) : subject.title
    }

    private var finalTitle: String {
        let typed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? "\(subjectName) \(format.titleWord)" : typed
    }

    private var startsAt: Date { start == .custom ? customStart : start.date() }
    private var needsTopicName: Bool { subject == .others && trimmedOtherTopic.isEmpty }
    private var hasEnoughQuestions: Bool { totalQuestions >= questionsPerRound }
    private var canCreate: Bool { startsAt > Date() && !needsTopicName && hasEnoughQuestions }

    /// Enough for every round of a full tournament, plus one spare round.
    private var questionsNeeded: Int {
        // Same rule as Tournament.roundsNeeded: each round keeps one player per group.
        var remaining = capacity, rounds = 0
        while remaining > 1 {
            remaining = (remaining + format.groupSize - 1) / format.groupSize
            rounds += 1
        }
        return (max(rounds, 1) + 1) * questionsPerRound
    }

    private var totalQuestions: Int { customQuestions.count }

    /// The AI writes at one level: the middle of the chosen range (same as Tournament.difficultyLevel).
    private var aiLevel: Int { min(4, max(1, (level.range.lowerBound + level.range.upperBound) / 2)) }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                subjectSection
                formatSection
                levelSection
                whenSection
                questionsSection
                aiSection
                moreSection
                summarySection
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
                // The number pad has no return key; Done applies the typed number of places.
                ToolbarItemGroup(placement: .keyboard) {
                    if isTypingPlaces {
                        Spacer()
                        Button("Done") { isTypingPlaces = false }
                    }
                }
            }
            // A typed number outside 2…256 is pulled back into range.
            .onChange(of: capacity) { _, newValue in
                let clamped = min(Tournament.maxCapacity, max(2, newValue))
                if clamped != newValue { capacity = clamped }
            }
            .sheet(item: $editingQuestion) { question in
                QuestionEditorView(question: question) { saved in
                    if let i = customQuestions.firstIndex(where: { $0.id == saved.id }) {
                        customQuestions[i] = saved
                    } else {
                        customQuestions.append(saved)
                    }
                }
            }
            .sheet(isPresented: $showAskAI) {
                GenerateQuestionsView(subjectName: subjectName,
                                      quizSubject: subject.quizSubject,
                                      level: aiLevel,
                                      existing: customQuestions.map(\.text)) { added in
                    customQuestions += added
                }
            }
        }
        .tint(.btTealText)
    }

    // MARK: Sections

    private var nameSection: some View {
        Section {
            TextField(finalTitle, text: $title)
        } header: {
            Text("Name")
        } footer: {
            Text("Leave it empty to use “\(finalTitle)”.")
        }
        .listRowBackground(Color.btSurface)
    }

    private var subjectSection: some View {
        Section {
            ChoiceGrid(items: SubjectChoice.allCases, selection: $subject, columns: 3) { subject in
                ChoiceLabel(title: subject.title)
            }
            if subject == .others {
                TextField("Topic name, e.g. Football", text: $otherTopic)
                    .textInputAutocapitalization(.words)
            }
        } header: {
            Text("Subject")
        } footer: {
            if subject == .others {
                Text("Type what the tournament is about. You can write the questions yourself or ask the AI below.")
            }
        }
        .listRowBackground(Color.btSurface)
    }

    private var formatSection: some View {
        Section("Format") {
            ChoiceGrid(items: FormatPreset.offered, selection: $format, columns: 1) { preset in
                ChoiceLabel(title: preset.title, detail: preset.shortTitle, icon: preset.icon)
            }
        }
        .listRowBackground(Color.btSurface)
    }

    private var levelSection: some View {
        Section("Difficulty") {
            ChoiceGrid(items: LevelPreset.allCases, selection: $level, columns: 4) { preset in
                ChoiceLabel(title: preset.title, detail: preset.detail)
            }
        }
        .listRowBackground(Color.btSurface)
    }

    /// "Wed 30 Dec at 20:00"
    private func dayAndTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE d MMM 'at' HH:mm"
        return formatter.string(from: date)
    }

    private func timeOnly(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    @ViewBuilder
    private var whenSection: some View {
        // 1. When it starts
        Section {
            ChoiceGrid(items: StartPreset.available, selection: $start, columns: 2) { preset in
                ChoiceLabel(title: preset.title, detail: preset == .custom ? nil : preset.timeText)
            }
            if start == .custom {
                DatePicker("Start time", selection: $customStart, in: Date()...)
            }
            Label("Starts \(dayAndTime(startsAt))", systemImage: "calendar")
                .btFont(size: 14, weight: .semibold)
                .foregroundStyle(Color.btTealText)
        } header: {
            Text("When it starts")
        } footer: {
            Text("The lobby opens 5 minutes before. Groups are drawn at the start time.")
        }
        .listRowBackground(Color.btSurface)

        // 2. How long it stays open
        Section {
            Picker("Stays open for", selection: $durationMinutes) {
                Text("15 min").tag(15)
                Text("30 min").tag(30)
                Text("1 hour").tag(60)
            }
            .pickerStyle(.segmented)
            Label("Open \(timeOnly(startsAt)) – \(timeOnly(startsAt.addingTimeInterval(Double(durationMinutes) * 60)))",
                  systemImage: "clock")
                .btFont(size: 14, weight: .semibold)
                .foregroundStyle(Color.btTealText)
        } header: {
            Text("How long it stays open")
        } footer: {
            Text("If it never gets going, it closes at the end time.")
        }
        .listRowBackground(Color.btSurface)

        // 3. How many players
        Section {
            HStack {
                Text("Places")
                Spacer()
                TextField("Places", value: $capacity, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .focused($isTypingPlaces)
                Stepper("Places", value: $capacity, in: 2...Tournament.maxCapacity)
                    .labelsHidden()
            }
            HStack(spacing: 6) {
                ForEach([16, 32, 64, 128, 256], id: \.self) { size in
                    Button("\(size)") { capacity = size }
                        .btFont(size: 13, weight: .semibold)
                        .foregroundStyle(capacity == size ? Color.white : Color.btTealText)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(Capsule().fill(capacity == size ? Color.btButtonGreen : Color.btMintFill))
                        .buttonStyle(.plain)
                }
            }
        } header: {
            Text("How many players")
        } footer: {
            Text("The most players who can join, from 2 to \(Tournament.maxCapacity). Type a number or tap a quick pick.")
        }
        .listRowBackground(Color.btSurface)
    }

    private var questionsSection: some View {
        Section {
            ForEach(customQuestions) { question in
                Button { editingQuestion = question } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: question.kind.icon)
                            .foregroundStyle(Color.btTealText)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(question.text)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.btInk)
                                .lineLimit(2)
                            Text("Answer: \(question.answerSummary)")
                                .font(.caption)
                                .foregroundStyle(Color.btMuted)
                                .lineLimit(1)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .onDelete { customQuestions.remove(atOffsets: $0) }

            Menu {
                ForEach(QuestionKind.allCases) { kind in
                    Button { editingQuestion = .template(kind) } label: {
                        Label(kind.title, systemImage: kind.icon)
                    }
                }
            } label: {
                Label("Write a question", systemImage: "square.and.pencil")
            }

        } header: {
            Text("Questions · \(totalQuestions)")
        } footer: {
            Text(questionsFooter)
        }
        .listRowBackground(Color.btSurface)
    }

    private var questionsFooter: String {
        let needed = "About \(questionsNeeded) are needed for \(capacity) players."
        if customQuestions.isEmpty {
            return "\(needed) Write your own, or ask the AI to make some below."
        }
        let missing = questionsNeeded - customQuestions.count
        let more = missing > 0 ? " \(missing) more would cover every round; otherwise rounds reuse questions." : ""
        return "\(needed)\(more) Tap a question to edit it, or swipe left to remove it."
    }

    private var aiSection: some View {
        Section {
            Button {
                showAskAI = true
            } label: {
                // Same gradient capsule as the app's main buttons, a bit slimmer.
                Label("Generate questions", systemImage: "sparkles")
                    .btFont(size: 16, weight: .semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background {
                        Capsule().fill(LinearGradient.btButton)
                            .shadow(color: Color.btButtonStart.opacity(0.35), radius: 8, y: 4)
                    }
                    .contentShape(Capsule())
            }
            .buttonStyle(GenerateButtonPress())
            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
        } header: {
            Text("AI questions")
        } footer: {
            Text("Pick a topic, question type and difficulty, and the AI writes \(subjectName) questions. Keep the ones you like and they're added to the list above.")
        }
        .listRowBackground(Color.btSurface)
    }

    private var moreSection: some View {
        Section {
            DisclosureGroup("More options", isExpanded: $showMore) {
                TextField("Short description (optional)", text: $summary, axis: .vertical)
                    .lineLimit(2...4)
                TextField("Topic, e.g. Education access (optional)", text: $topic)
                Picker("SDG", selection: $sdgNumber) {
                    Text("None").tag(0)
                    ForEach(1...17, id: \.self) { Text("SDG \($0)").tag($0) }
                }
                Stepper("\(questionsPerRound.counted("question")) per round", value: $questionsPerRound, in: 1...15)
                Stepper("\(secondsPerQuestion) seconds per question",
                        value: $secondsPerQuestion, in: 10...120, step: 5)
            }
        }
        .listRowBackground(Color.btSurface)
    }

    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(finalTitle)
                    .font(.headline)
                    .foregroundStyle(Color.btInk)
                Text(summaryLine)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
                if needsTopicName {
                    Text("Type a topic name for “Others”.")
                        .font(.footnote)
                        .foregroundStyle(Color.btDanger)
                } else if !hasEnoughQuestions {
                    Text("Add at least \(questionsPerRound.counted("question")), enough for one round (\(totalQuestions) so far).")
                        .font(.footnote)
                        .foregroundStyle(Color.btDanger)
                } else if !canCreate {
                    Text("Pick a start time in the future.")
                        .font(.footnote)
                        .foregroundStyle(Color.btDanger)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Ready to create")
        }
        .listRowBackground(Color.btSurface)
    }

    private var summaryLine: String {
        let formatter = DateFormatter()
        formatter.dateFormat = Calendar.current.isDateInToday(startsAt) ? "'Today' HH:mm"
            : Calendar.current.isDateInTomorrow(startsAt) ? "'Tomorrow' HH:mm" : "EEE d MMM, HH:mm"
        let questions = totalQuestions > 0 ? totalQuestions.counted("question") : "no questions yet"
        return "\(formatter.string(from: startsAt)) · \(capacity) places · \(format.shortTitle) · \(level.title) · \(questions)"
    }

    // MARK: Create

    private func create() {
        let trimmedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        var tournament = Tournament(
            title: finalTitle,
            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
            sdg: sdgNumber == 0 ? "" : "SDG \(sdgNumber)",
            topic: trimmedTopic.isEmpty ? subjectName : trimmedTopic,
            subject: subjectName,      // "Others" saves the typed topic, e.g. "Football"
            minLevel: level.range.lowerBound,
            maxLevel: level.range.upperBound,
            secondsPerQuestion: secondsPerQuestion,
            capacity: capacity,
            participantCount: 0,
            startsAt: startsAt,
            durationMinutes: durationMinutes,
            inviteCode: Self.makeInviteCode(),
            groupSize: format.groupSize,
            questionsPerRound: questionsPerRound
        )
        // Written here or picked from the AI chat.
        tournament.questions = customQuestions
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

// MARK: - Presets

/// The four game subjects, plus "Others" where the admin types their own topic.
private enum SubjectChoice: String, CaseIterable, Identifiable {
    case logic, science, history, tech, others

    var id: String { rawValue }

    var quizSubject: QuizSubject? {
        switch self {
        case .logic: .logic
        case .science: .science
        case .history: .history
        case .tech: .tech
        case .others: nil
        }
    }

    var title: String { quizSubject?.rawValue ?? "Others" }
}

/// How many players meet in each match. Timings live under "More options".
enum FormatPreset: String, CaseIterable, Identifiable {
    case duels, trios, classic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .duels: "Quick duels"
        case .trios: "Trio clash"
        case .classic: "Classic groups"
        }
    }

    /// Group size in words, shown under the title and in the summary.
    var shortTitle: String {
        switch self {
        case .duels: "1-on-1"
        case .trios: "Groups of 3"
        case .classic: "Groups of 4"
        }
    }

    /// Used in the default name, e.g. "Science Duels".
    var titleWord: String {
        switch self {
        case .duels: "Duels"
        case .trios: "Trio Clash"
        case .classic: "Cup"
        }
    }

    var icon: String {
        switch self {
        case .duels: "person.2"
        case .trios: "person.3"
        case .classic: "person.3.sequence"
        }
    }

    /// Formats admins can pick right now. Dec 2026: 1-on-1 only for now; trios and groups
    /// of 4 still work (older tournaments use them) and can be offered again by adding them here.
    static let offered: [FormatPreset] = [.duels]

    var groupSize: Int {
        switch self {
        case .duels: 2
        case .trios: 3
        case .classic: 4
        }
    }
}

/// Difficulty as a level range on the game's 1–4 scale.
enum LevelPreset: String, CaseIterable, Identifiable {
    case easy, mixed, medium, hard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .easy: "Easy"
        case .mixed: "Mixed"
        case .medium: "Medium"
        case .hard: "Hard"
        }
    }

    var range: ClosedRange<Int> {
        switch self {
        case .easy: 1...2
        case .mixed: 1...4
        case .medium: 2...3
        case .hard: 3...4
        }
    }

    var detail: String { Tournament.levelText(range.lowerBound, range.upperBound) }
}

/// Common start times, plus "Pick a time" for anything else.
enum StartPreset: String, CaseIterable, Identifiable {
    case inOneHour, tonight, tomorrow, custom

    var id: String { rawValue }

    /// "Tonight" is only offered while 8 pm is still more than an hour away.
    static var available: [StartPreset] {
        allCases.filter { $0 != .tonight || $0.date().timeIntervalSinceNow > 3600 }
    }

    var title: String {
        switch self {
        case .inOneHour: "In 1 hour"
        case .tonight: "Tonight"
        case .tomorrow: "Tomorrow"
        case .custom: "Pick a time"
        }
    }

    func date(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        switch self {
        case .inOneHour, .custom:
            return calendar.date(byAdding: .hour, value: 1, to: now) ?? now
        case .tonight:
            return calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now) ?? now
        case .tomorrow:
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
            return calendar.date(bySettingHour: 20, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        }
    }

    var timeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date())
    }
}

// MARK: - Choice buttons

/// A grid of tappable choices; the selected one is filled in.
/// Shared by New tournament and Edit details.
struct ChoiceGrid<Item: Identifiable & Hashable, Label: View>: View {
    let items: [Item]
    /// nil = none selected (e.g. an older tournament whose levels match no preset).
    @Binding var selection: Item?
    let columns: Int
    @ViewBuilder let label: (Item) -> Label

    init(items: [Item], selection: Binding<Item?>, columns: Int, @ViewBuilder label: @escaping (Item) -> Label) {
        self.items = items
        _selection = selection
        self.columns = columns
        self.label = label
    }

    init(items: [Item], selection: Binding<Item>, columns: Int, @ViewBuilder label: @escaping (Item) -> Label) {
        self.init(items: items,
                  selection: Binding<Item?>(get: { selection.wrappedValue },
                                            set: { if let new = $0 { selection.wrappedValue = new } }),
                  columns: columns, label: label)
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(items) { item in
                let isSelected = item == selection
                Button {
                    selection = item
                } label: {
                    label(item)
                        .foregroundStyle(isSelected ? Color.white : Color.btTealText)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(isSelected ? Color.btButtonGreen : Color.btMintFill)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

struct ChoiceLabel: View {
    let title: String
    var detail: String? = nil
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            if let icon {
                Image(systemName: icon)
                    .btFont(size: 18)
                    .frame(width: 26)
            }
            VStack(alignment: icon == nil ? .center : .leading, spacing: 2) {
                Text(title)
                    .btFont(size: 14, weight: .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let detail {
                    Text(detail)
                        .btFont(size: 11)
                        .opacity(0.85)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }
            if icon != nil { Spacer(minLength: 0) }
        }
        .multilineTextAlignment(icon == nil ? .center : .leading)
    }
}

/// Press feedback for the Generate questions button (matches BTButtonStyle).
private struct GenerateButtonPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

#Preview {
    NewTournamentView()
        .previewEnvironment()
}
