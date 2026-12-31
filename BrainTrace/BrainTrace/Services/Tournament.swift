//
//  Tournament.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 04/12/2026.
//
//  Knockout format (Dec 2026): players are drawn at random into groups of 2, 3 or 4
//  (the admin picks). Everyone in a group answers the same questions; the best score
//  in each group goes through to the next round. Rounds repeat until one final group
//  decides 1st, 2nd, 3rd… Players knocked out earlier are placed by the round they
//  reached, then by how they did in it.
//
//  Questions can be multiple choice, true/false, fill in the blank, pick all that
//  apply, or put in order.
//

import Foundation

// MARK: - Question types

enum QuestionKind: String, Codable, CaseIterable, Identifiable {
    case multipleChoice, trueFalse, fillBlank, multiSelect, ordering

    var id: String { rawValue }

    var title: String {
        switch self {
        case .multipleChoice: "Multiple choice"
        case .trueFalse: "True or false"
        case .fillBlank: "Fill in the blank"
        case .multiSelect: "Pick all that apply"
        case .ordering: "Put in order"
        }
    }

    var shortTitle: String {
        switch self {
        case .multipleChoice: "Choice"
        case .trueFalse: "True/False"
        case .fillBlank: "Blank"
        case .multiSelect: "Pick all"
        case .ordering: "Order"
        }
    }

    var icon: String {
        switch self {
        case .multipleChoice: "list.bullet.circle"
        case .trueFalse: "checkmark.circle.badge.xmark"
        case .fillBlank: "character.cursor.ibeam"
        case .multiSelect: "checklist"
        case .ordering: "arrow.up.arrow.down.circle"
        }
    }

    /// Shown to the player above the answers.
    var instruction: String {
        switch self {
        case .multipleChoice: "Pick one answer."
        case .trueFalse: "Is this statement true or false?"
        case .fillBlank: "Type the missing word or number."
        case .multiSelect: "Select every correct answer."
        case .ordering: "Use the arrows to put these in the right order."
        }
    }
}

// MARK: - Questions

struct TournamentQuestion: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: QuestionKind = .multipleChoice
    var text = ""
    /// Multiple choice / pick all: the choices. True or false: ["True", "False"].
    /// Put in order: the items in the *correct* order (players see them shuffled).
    var options = ["", "", ""]
    var correctIndex = 0                  // multiple choice, true or false
    var correctIndices: [Int] = []        // pick all that apply
    var acceptedAnswers: [String] = []    // fill in the blank
    var explanationTitle = ""     // shown after answering: why the answer is right
    var explanation = ""
    var tipTitle = ""             // shown after answering: why the others are wrong
    var tip = ""

    static let blank = "___"

    enum CodingKeys: String, CodingKey {
        case id, kind, text, options, correctIndex, correctIndices, acceptedAnswers
        case explanationTitle, explanation, tipTitle, tip
    }
}

extension TournamentQuestion {
    /// Questions saved before the new types existed are read as multiple choice.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try c.decodeIfPresent(QuestionKind.self, forKey: .kind) ?? .multipleChoice
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        options = try c.decodeIfPresent([String].self, forKey: .options) ?? []
        correctIndex = try c.decodeIfPresent(Int.self, forKey: .correctIndex) ?? 0
        correctIndices = try c.decodeIfPresent([Int].self, forKey: .correctIndices) ?? []
        acceptedAnswers = try c.decodeIfPresent([String].self, forKey: .acceptedAnswers) ?? []
        explanationTitle = try c.decodeIfPresent(String.self, forKey: .explanationTitle) ?? ""
        explanation = try c.decodeIfPresent(String.self, forKey: .explanation) ?? ""
        tipTitle = try c.decodeIfPresent(String.self, forKey: .tipTitle) ?? ""
        tip = try c.decodeIfPresent(String.self, forKey: .tip) ?? ""
    }

    /// Ready-made starting point for each type in the editor.
    static func template(_ kind: QuestionKind) -> TournamentQuestion {
        switch kind {
        case .multipleChoice: TournamentQuestion(kind: kind, options: ["", "", "", ""])
        case .trueFalse: TournamentQuestion(kind: kind, options: ["True", "False"])
        case .fillBlank: TournamentQuestion(kind: kind, options: [], acceptedAnswers: [""])
        case .multiSelect: TournamentQuestion(kind: kind, options: ["", "", "", ""], correctIndices: [])
        case .ordering: TournamentQuestion(kind: kind, options: ["", "", ""])
        }
    }

    /// Checks one player's answer.
    func isCorrect(_ response: QuestionResponse?) -> Bool {
        guard let response else { return false }
        switch kind {
        case .multipleChoice, .trueFalse:
            return response.choice == correctIndex
        case .multiSelect:
            guard let choices = response.choices, !choices.isEmpty else { return false }
            return Set(choices) == Set(correctIndices)
        case .fillBlank:
            guard let typed = response.text else { return false }
            let answer = Self.normalized(typed)
            return !answer.isEmpty && acceptedAnswers.map { Self.normalized($0) }.contains(answer)
        case .ordering:
            return response.order == Array(options.indices)
        }
    }

    /// "  The Nile. " → "the nile", so small typing differences don't cost the point.
    static func normalized(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let kept = folded.unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0) || $0 == " " || $0 == "." || $0 == "-"
        }
        return String(String.UnicodeScalarView(kept))
            .split(separator: " ").joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ". "))
    }

    /// One line describing the right answer (lists, feedback, admin rows).
    var answerSummary: String {
        switch kind {
        case .multipleChoice, .trueFalse:
            return options.indices.contains(correctIndex) ? options[correctIndex] : "?"
        case .multiSelect:
            return correctIndices.sorted().compactMap { options.indices.contains($0) ? options[$0] : nil }
                .joined(separator: ", ")
        case .fillBlank:
            return acceptedAnswers.filter { !$0.isEmpty }.joined(separator: " / ")
        case .ordering:
            return options.joined(separator: " → ")
        }
    }

    /// The order players first see "Put in order" items in: shuffled the same way on
    /// every phone, and never already correct.
    var shuffledOrder: [Int] {
        let indices = Array(options.indices)
        guard indices.count > 1 else { return indices }
        var shuffled = indices.sorted { Self.stableHash("\(id)-\($0)") < Self.stableHash("\(id)-\($1)") }
        if shuffled == indices { shuffled.append(shuffled.removeFirst()) }
        return shuffled
    }

    /// FNV-1a: the same on every device (Swift's `hashValue` changes per launch).
    static func stableHash(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}

/// What a player answered. All empty = time ran out.
struct QuestionResponse: Codable, Hashable {
    var choice: Int?
    var choices: [Int]?
    var text: String?
    var order: [Int]?
    var answeredAt = Date()

    var isEmpty: Bool { choice == nil && (choices ?? []).isEmpty && (text ?? "").isEmpty && order == nil }
}

// MARK: - Rounds and groups

struct MatchGroup: Identifiable, Codable, Hashable {
    var id = UUID()
    var playerIDs: [String]
    /// Best first. Saved by the host when the round closes.
    var ranking: [String]?

    var winnerID: String? { ranking?.first ?? (playerIDs.count == 1 ? playerIDs.first : nil) }
    var isBye: Bool { playerIDs.count == 1 }
}

struct TournamentRound: Identifiable, Codable, Hashable {
    var number: Int                  // 1, 2, 3…
    var questionIDs: [UUID]
    var groups: [MatchGroup]
    var startedAt: Date              // can be a few seconds ahead: a short break between rounds
    var closesAt: Date
    var isClosed = false
    /// Players who lost connection and didn't come back in time. They can't win their group.
    var forfeits: [String]? = nil

    var id: Int { number }
    var isFinal: Bool { groups.count == 1 }
    var playerIDs: [String] { groups.flatMap(\.playerIDs) }

    func group(of playerID: String) -> MatchGroup? {
        groups.first { $0.playerIDs.contains(playerID) }
    }

    func isForfeited(_ playerID: String) -> Bool { forfeits?.contains(playerID) == true }

    /// The only player left in a group after everyone else lost connection: they win it.
    func winnerByForfeit(of group: MatchGroup) -> String? {
        guard !group.isBye else { return nil }
        let left = group.playerIDs.filter { !isForfeited($0) }
        return left.count == 1 ? left.first : nil
    }
}

// MARK: - Tournament

enum TournamentPhase {
    case upcoming, lobbyOpen, live, ended, cancelled
}

struct Tournament: Identifiable, Codable {
    var id = UUID()
    var title: String
    var summary: String
    var sdg: String              // "SDG 9"
    var topic: String            // "Education access"
    var subject: String          // "Logic"
    var minLevel: Int
    var maxLevel: Int
    var secondsPerQuestion: Int
    var capacity: Int
    var participantCount: Int
    var startsAt: Date
    var durationMinutes: Int
    var inviteCode: String
    var isCancelled = false
    var questions: [TournamentQuestion] = []

    // Knockout format
    var groupSize = 4                       // 2, 3 or 4 players per group
    var questionsPerRound = 5
    var rounds: [TournamentRound] = []
    var isComplete = false                  // the final group has been decided
    var removedPlayerIDs: [String] = []     // taken off the list by the admin before the start
    var createdByID: String = ""            // account of the admin who made it ("" for older tournaments)

    enum CodingKeys: String, CodingKey {
        case id, title, summary, sdg, topic, subject, minLevel, maxLevel, secondsPerQuestion
        case capacity, participantCount, startsAt, durationMinutes, inviteCode, isCancelled, questions
        case groupSize, questionsPerRound, rounds, isComplete, removedPlayerIDs, createdByID
    }
}

extension Tournament {
    /// Tournaments saved before the knockout format get its defaults.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        sdg = try c.decodeIfPresent(String.self, forKey: .sdg) ?? ""
        topic = try c.decodeIfPresent(String.self, forKey: .topic) ?? ""
        subject = try c.decodeIfPresent(String.self, forKey: .subject) ?? "Logic"
        minLevel = try c.decodeIfPresent(Int.self, forKey: .minLevel) ?? 1
        maxLevel = try c.decodeIfPresent(Int.self, forKey: .maxLevel) ?? 4
        secondsPerQuestion = try c.decodeIfPresent(Int.self, forKey: .secondsPerQuestion) ?? 30
        capacity = try c.decodeIfPresent(Int.self, forKey: .capacity) ?? 50
        participantCount = try c.decodeIfPresent(Int.self, forKey: .participantCount) ?? 0
        startsAt = try c.decode(Date.self, forKey: .startsAt)
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 30
        inviteCode = try c.decodeIfPresent(String.self, forKey: .inviteCode) ?? ""
        isCancelled = try c.decodeIfPresent(Bool.self, forKey: .isCancelled) ?? false
        questions = try c.decodeIfPresent([TournamentQuestion].self, forKey: .questions) ?? []
        groupSize = try c.decodeIfPresent(Int.self, forKey: .groupSize) ?? 4
        questionsPerRound = try c.decodeIfPresent(Int.self, forKey: .questionsPerRound) ?? 5
        rounds = try c.decodeIfPresent([TournamentRound].self, forKey: .rounds) ?? []
        isComplete = try c.decodeIfPresent(Bool.self, forKey: .isComplete) ?? false
        removedPlayerIDs = try c.decodeIfPresent([String].self, forKey: .removedPlayerIDs) ?? []
        createdByID = try c.decodeIfPresent(String.self, forKey: .createdByID) ?? ""
    }
}

// MARK: - Bracket helpers

extension Tournament {
    var hasStarted: Bool { !rounds.isEmpty }
    var currentRound: TournamentRound? { rounds.last }
    var openRound: TournamentRound? { rounds.last.flatMap { $0.isClosed ? nil : $0 } }

    /// Everyone who was in the draw.
    var bracketPlayerIDs: [String] { rounds.first?.playerIDs ?? [] }

    /// Only the final crowns a champion. A tournament the host ended earlier has standings but no champion.
    var championID: String? {
        guard isComplete, let last = rounds.last, last.isClosed, last.isFinal else { return nil }
        return last.groups.first?.winnerID
    }

    /// A knockout needs someone to play against.
    static let minimumPlayers = 2

    /// The end time passed and the groups were never drawn.
    func neverStarted(at now: Date = Date()) -> Bool { !isCancelled && !hasStarted && phase(at: now) == .ended }

    /// "Easy to Expert", or just "Hard" when it's one level.
    var levelText: String { Self.levelText(minLevel, maxLevel) }

    static func levelText(_ low: Int, _ high: Int) -> String {
        let name = { (level: Int) in Difficulty(rawValue: min(4, max(1, level)))?.title ?? "Easy" }
        return low == high ? name(low) : "\(name(low)) to \(name(high))"
    }

    func questions(in round: TournamentRound) -> [TournamentQuestion] {
        round.questionIDs.compactMap { id in questions.first { $0.id == id } }
    }

    /// Questions already played in a round can't be edited or deleted.
    func isUsed(_ question: TournamentQuestion) -> Bool {
        rounds.contains { $0.questionIDs.contains(question.id) }
    }

    /// "Final", "Semi-final" or "Round 2".
    func roundName(_ round: TournamentRound) -> String {
        if round.isFinal { return "Final" }
        let next = (round.groups.count + groupSize - 1) / groupSize
        if next == 1 { return "Semi-final" }
        return "Round \(round.number)"
    }

    /// How many rounds a bracket of `players` needs with this group size.
    func roundsNeeded(for players: Int) -> Int {
        guard players > 1 else { return players == 1 ? 1 : 0 }
        var remaining = players, rounds = 0
        while remaining > 1 {
            remaining = (remaining + groupSize - 1) / groupSize
            rounds += 1
        }
        return rounds
    }

    /// Time to answer a round, plus a little for reading the feedback.
    var roundSeconds: Int { questionsPerRound * (secondsPerQuestion + 8) + 20 }

    var formatLine: String {
        groupSize == 2 ? "1-on-1 knockout · winner advances" : "Groups of \(groupSize) · winner advances, the rest are eliminated"
    }
}

/// Round 1: shuffles the players into groups that differ in size by at most one.
/// Later rounds keep the bracket order, so neighbouring groups' winners meet next
/// (that's what makes the branches). A group of one is a bye (goes straight through).
enum BracketDraw {
    /// `seed` (the tournament's id) decides the random order, so every phone draws the same groups.
    static func groups(for playerIDs: [String], size: Int, keepOrder: Bool = false, seed: String = "") -> [MatchGroup] {
        guard !playerIDs.isEmpty else { return [] }
        let ordered = keepOrder ? playerIDs : playerIDs.sorted {
            (TournamentQuestion.stableHash(seed + $0), $0) < (TournamentQuestion.stableHash(seed + $1), $1)
        }
        return chunks(count: ordered.count, size: size).map { indices in
            MatchGroup(playerIDs: indices.map { ordered[$0] })
        }
    }

    /// Splits 0..<count into back-to-back runs of nearly equal size (bigger runs first).
    static func chunks(count: Int, size: Int) -> [[Int]] {
        guard count > 0 else { return [] }
        let size = min(4, max(2, size))
        let buckets = max(1, (count + size - 1) / size)
        let base = count / buckets, extra = count % buckets
        var result: [[Int]] = [], start = 0
        for b in 0..<buckets {
            let length = base + (b < extra ? 1 : 0)
            result.append(Array(start..<(start + length)))
            start += length
        }
        return result
    }
}

// MARK: - Time and display helpers

extension Tournament {
    /// The most players one tournament can take.
    static let maxCapacity = 256

    var questionCount: Int { questions.count }
    var isFull: Bool { participantCount >= capacity }
    var endsAt: Date { startsAt.addingTimeInterval(Double(durationMinutes) * 60) }
    var lobbyOpensAt: Date { startsAt.addingTimeInterval(-300) }
    var currentPhase: TournamentPhase { phase(at: Date()) }

    /// Before the draw the phase follows the clock. Once the host draws round 1 the
    /// tournament is live until the final is decided.
    func phase(at now: Date) -> TournamentPhase {
        if isCancelled { return .cancelled }
        if isComplete { return .ended }
        if hasStarted { return .live }
        if now >= endsAt { return .ended }      // never started
        if now >= startsAt { return .live }
        if now >= lobbyOpensAt { return .lobbyOpen }
        return .upcoming
    }

    var phaseLabel: String {
        switch currentPhase {
        case .upcoming: "Upcoming"
        case .lobbyOpen: "Lobby open"
        case .live: hasStarted ? "Live · \(currentRound.map(roundName) ?? "")" : "Starting"
        case .ended: "Ended"
        case .cancelled: "Cancelled"
        }
    }

    var startTimeText: String { formatted(startsAt, "HH:mm") }

    var badge: String {
        let time = formatted(startsAt, "HH:mm")
        let calendar = Calendar.current
        if calendar.isDateInToday(startsAt) { return "TODAY · \(time)" }
        if calendar.isDateInTomorrow(startsAt) { return "TOMORROW · \(time)" }
        return "\(formatted(startsAt, "EEE, d MMM").uppercased()) · \(time)"
    }

    var badgeStyle: BadgeStyle {
        let calendar = Calendar.current
        return calendar.isDateInToday(startsAt) || calendar.isDateInTomorrow(startsAt) ? .mint : .lavender
    }

    var details: String {
        joined([sdg, topic, "\(participantCount) joined", groupSize == 2 ? "Duels" : "Groups of \(groupSize)"])
    }

    var featuredSummary: String { joined([sdg, summary]) }

    /// "SDG 4 · Education" without stray dots when a part is empty.
    private func joined(_ parts: [String]) -> String {
        parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var featuredDetails: String {
        "\(participantCount.counted("learner")) · \(groupSize == 2 ? "1-on-1 knockout" : "Groups of \(groupSize)") · \(levelText)"
    }

    var scheduleLine: String {
        let range = "\(formatted(startsAt, "HH:mm"))–\(formatted(endsAt, "HH:mm"))"
        let day = formatted(startsAt, "EEE d MMM")
        return Calendar.current.isDateInToday(startsAt) ? "Today, \(day), \(range)" : "\(day), \(range)"
    }

    var lobbyOpensText: String {
        "Lobby opens at \(formatted(lobbyOpensAt, "HH:mm"))"
    }

    private func formatted(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

// MARK: - Player progress, notices and results

/// Legacy (before rounds): kept so older saved data still loads.
struct Attempt: Codable {
    var answers: [UUID: Int] = [:]
    var currentIndex = 0
    var isFinished = false
    var questionStartedAt: [UUID: Date]? = nil
}

/// One player's play in one round.
struct RoundPlay: Codable {
    var responses: [UUID: QuestionResponse] = [:]
    /// When each question was first shown, so leaving and coming back doesn't reset its timer.
    var startedAt: [UUID: Date] = [:]
    var currentIndex = 0
    var isFinished = false
}

/// How a player did in one round. Ranks by points (correct and fast), then correct, then speed.
struct RoundScore {
    var correct = 0
    var answered = 0
    var seconds = 0.0
    var points = 0
    var isFinished = false
}

extension TournamentQuestion {
    /// Each question is worth up to 100 points: 100 for an instant right answer, sliding
    /// down to 50 at the last second. Wrong or no answer: 0.
    static let maxPoints = 100

    static func points(correct: Bool, seconds: Double, limit: Double) -> Int {
        guard correct else { return 0 }
        let used = min(max(seconds, 0), max(limit, 1)) / max(limit, 1)
        return Int((Double(maxPoints) * (1 - 0.5 * used)).rounded())
    }
}

struct TournamentNotice: Identifiable, Codable {
    enum Kind: String, Codable { case cancelled, started, rescheduled }

    var tournamentID: UUID
    var kind: Kind
    var tournamentTitle: String
    var message: String
    /// For `.rescheduled`: the schedule being acknowledged.
    var scheduleKey: String?
    var date = Date()
    var seen = false

    /// Stable, and different for each event (a second reschedule is a new pop-up).
    var id: String { "\(tournamentID.uuidString).\(kind.rawValue).\(scheduleKey ?? "")" }

    var heading: String {
        switch kind {
        case .cancelled: "Tournament cancelled"
        case .started: "Tournament started"
        case .rescheduled: "Schedule changed"
        }
    }

    var icon: String {
        switch kind {
        case .cancelled: "xmark.octagon"
        case .started: "flag.checkered"
        case .rescheduled: "calendar.badge.clock"
        }
    }
}

/// A player's final (or current) place in the tournament.
struct Standing: Identifiable {
    let playerID: String
    let name: String
    let correct: Int          // across every round played
    let answered: Int
    let rank: Int             // 1st, 2nd, 3rd… no shared places
    let roundReached: Int
    let isStillIn: Bool
    let isYou: Bool
    /// Match points summed over rounds (only used to order players inside a shared place).
    var points: Int = 0
    /// Knockout place: "1st", "2nd" for the final; players out in the same round share
    /// a place, e.g. "5th–8th". "–" while still in.
    var placeText: String = ""
    /// "Champion", "Runner-up", "Out in semi-final", "Still in · final"…
    var resultText: String = ""
    var id: String { playerID }
}

struct TournamentResults {
    var standings: [Standing] = []            // best first
    var accuracyPerQuestion: [(label: String, value: Double)] = []   // 0...1
    var learnerCount: Int { standings.count }
    var you: Standing? { standings.first { $0.isYou } }
    var averageCorrect: Double {
        standings.isEmpty ? 0 : Double(standings.map(\.correct).reduce(0, +)) / Double(standings.count)
    }
}

/// "1st", "2nd", "3rd", "4th"…
func ordinal(_ n: Int) -> String {
    let suffix: String
    switch (n % 10, n % 100) {
    case (1, let t) where t != 11: suffix = "st"
    case (2, let t) where t != 12: suffix = "nd"
    case (3, let t) where t != 13: suffix = "rd"
    default: suffix = "th"
    }
    return "\(n)\(suffix)"
}

extension Tournament {
    /// Maps the tournament's subject onto the four mastery subjects (Feature 10).
    var quizSubject: QuizSubject { QuizSubject(rawValue: subject) ?? .logic }

    /// true for an "Others" tournament whose subject is a typed topic (e.g. "Football").
    var isCustomSubject: Bool { QuizSubject(rawValue: subject) == nil }

    /// Middle of the level range, on the 1–4 difficulty scale used by match history.
    var difficultyLevel: Int { min(4, max(1, (minLevel + maxLevel) / 2)) }
}

extension Int {
    /// "1 question", "5 questions".
    func counted(_ noun: String) -> String { "\(self) \(noun)\(self == 1 ? "" : "s")" }
}
