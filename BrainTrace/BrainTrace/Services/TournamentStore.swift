//
//  TournamentStore.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//  Integration: uses @Observable (like AuthService) instead of
//  Combine's ObservableObject, so views read it with @Environment.
//
//  Online (26 Dec): tournaments and every player's joins/answers are shared through
//  Firestore, so all phones see the same tournaments, headcounts, lobbies and results.
//    tournaments/{id}        = { json: <Tournament>, updatedAt }   (admins create / edit / cancel)
//    tournamentPlayers/{uid} = { json: <PlayerEntry>, updatedAt }  (each player writes only their own)
//  The last state is also kept on the phone, so the screen still works offline or
//  before the Firestore rules are added.
//

import SwiftUI
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

enum TournamentError: LocalizedError {
    case closed, full, locked
    case capacityTooLow(Int)
    case invalidQuestion(String)
    case noPlayers, noQuestions, alreadyStarted

    var errorDescription: String? {
        switch self {
        case .closed: "This tournament isn't open for joining."
        case .full: "This tournament is full."
        case .locked: "This can't be changed any more: the tournament has started or finished."
        case .capacityTooLow(let joined):
            joined > 0 ? "\(joined) learners have already joined, so places can't go below that."
                       : "There must be at least 1 place."
        case .invalidQuestion(let reason): reason
        case .noPlayers: "No one has joined yet, so there's no one to draw into groups."
        case .noQuestions: "Add at least one question before starting."
        case .alreadyStarted: "The groups have already been drawn."
        }
    }
}

/// Where the signed-in player stands in a tournament's bracket.
enum BracketStatus {
    case notJoined
    case removed                                   // the admin took you off the list
    case waitingForDraw                            // joined, groups not drawn yet
    case notInDraw                                 // joined too late for the draw
    case upcoming(TournamentRound, MatchGroup)     // drawn, round starts in a few seconds
    case playing(TournamentRound, MatchGroup)      // round open, you still have questions
    case waitingForGroup(TournamentRound, MatchGroup)   // you finished, others still playing
    case advanced(TournamentRound)                 // you won your group, next draw coming
    case eliminated(TournamentRound, place: Int)
    case finished(place: Int)                      // the tournament is over
}

@Observable
final class TournamentStore {
    private(set) var tournaments: [Tournament] = []

    /// Integration: each signed-in account's own joins, answers and seen notices,
    /// keyed by Firebase uid, so accounts on the same phone don't share them.
    private(set) var players: [String: PlayerEntry] = [:]
    private(set) var currentUserID: String?
    @ObservationIgnored private var currentUserName = "Player"

    /// Set when tournaments can't be shared online (offline or Firestore rule missing).
    private(set) var syncError: String?
    @ObservationIgnored private var tournamentListener: ListenerRegistration?
    @ObservationIgnored private var playerListener: ListenerRegistration?

    struct PlayerEntry: Codable {
        var name: String
        var joinedIDs: Set<UUID> = []
        var attempts: [UUID: Attempt] = [:]          // legacy, before rounds
        var seenCancellations: Set<UUID> = []
        /// Answers per round, keyed "<tournament id>#<round number>".
        var rounds: [String: RoundPlay] = [:]

        init(name: String) { self.name = name }

        enum CodingKeys: String, CodingKey { case name, joinedIDs, attempts, seenCancellations, rounds }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Player"
            joinedIDs = try c.decodeIfPresent(Set<UUID>.self, forKey: .joinedIDs) ?? []
            attempts = (try? c.decodeIfPresent([UUID: Attempt].self, forKey: .attempts)) ?? [:]
            seenCancellations = try c.decodeIfPresent(Set<UUID>.self, forKey: .seenCancellations) ?? []
            rounds = (try? c.decodeIfPresent([String: RoundPlay].self, forKey: .rounds)) ?? [:]
        }
    }

    // v3: starts empty. Older versions were seeded with sample tournaments.
    @ObservationIgnored private let storageKey = "braintrace.tournaments.v3"

    /// No sample data: tournaments only exist once an admin creates them.
    init() {
        load()
    }

    /// Called whenever the Firebase account or the player's name changes.
    func setCurrentUser(id: String?, name: String) {
        currentUserID = id
        currentUserName = name
        if id != nil { startListening() }
        if let id, players[id] != nil, players[id]?.name != name {
            players[id]?.name = name
            saveMe()
        }
    }

    private var me: PlayerEntry? { currentUserID.flatMap { players[$0] } }

    // MARK: Lookups

    var joinedIDs: Set<UUID> { me?.joinedIDs ?? [] }

    func tournament(_ id: UUID) -> Tournament? { tournaments.first { $0.id == id } }
    func isJoined(_ tournament: Tournament) -> Bool { joinedIDs.contains(tournament.id) }

    /// Questions can be added until the tournament ends; ones already played stay locked.
    func canEditQuestions(_ tournament: Tournament) -> Bool {
        let phase = tournament.currentPhase
        return phase != .ended && phase != .cancelled
    }

    func name(of playerID: String) -> String {
        playerID == currentUserID ? "You" : (players[playerID]?.name ?? "Player")
    }

    /// Accounts that joined and weren't removed by the admin.
    func joinedPlayerIDs(in tournament: Tournament) -> [String] {
        players.filter { $0.value.joinedIDs.contains(tournament.id) && !tournament.removedPlayerIDs.contains($0.key) }
            .map(\.key)
            .sorted { (players[$0]?.name ?? "") < (players[$1]?.name ?? "") }
    }

    /// Names of the other accounts that joined (for the lobby).
    func otherPlayers(in tournament: Tournament) -> [String] {
        joinedPlayerIDs(in: tournament).filter { $0 != currentUserID }.compactMap { players[$0]?.name }
    }

    private func index(of id: UUID) -> Int? { tournaments.firstIndex { $0.id == id } }

    /// Changes the current account's entry (creating it on first use).
    private func updateMe(_ change: (inout PlayerEntry) -> Void) {
        guard let id = currentUserID else { return }
        var entry = players[id] ?? PlayerEntry(name: currentUserName)
        entry.name = currentUserName
        change(&entry)
        players[id] = entry
    }

    /// Real headcount: the accounts that joined (minus anyone the admin removed).
    private func refreshCount(_ i: Int) {
        tournaments[i].participantCount = joinedPlayerIDs(in: tournaments[i]).count
    }

    private func refreshAllCounts() {
        for i in tournaments.indices { refreshCount(i) }
    }

    // MARK: Player actions

    func join(_ tournament: Tournament) throws {
        guard currentUserID != nil, let i = index(of: tournament.id), !isJoined(tournament) else { return }
        let phase = tournaments[i].currentPhase
        guard (phase == .upcoming || phase == .lobbyOpen) && !tournaments[i].hasStarted else { throw TournamentError.closed }
        guard !tournaments[i].isFull else { throw TournamentError.full }

        updateMe { $0.joinedIDs.insert(tournament.id) }
        refreshCount(i)
        saveMe()
    }

    /// Only before the groups are drawn: after that your place in the bracket stays.
    func leave(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), isJoined(tournament), !tournaments[i].hasStarted else { return }
        updateMe { $0.joinedIDs.remove(tournament.id) }
        refreshCount(i)
        saveMe()
    }

    private static func key(_ tournamentID: UUID, _ round: Int) -> String { "\(tournamentID.uuidString)#\(round)" }

    func roundPlay(for playerID: String? = nil, in tournamentID: UUID, round: Int) -> RoundPlay {
        guard let id = playerID ?? currentUserID else { return RoundPlay() }
        return players[id]?.rounds[Self.key(tournamentID, round)] ?? RoundPlay()
    }

    private func updateMyRound(_ tournamentID: UUID, _ round: Int, _ change: (inout RoundPlay) -> Void) {
        updateMe { entry in
            var play = entry.rounds[Self.key(tournamentID, round)] ?? RoundPlay()
            change(&play)
            entry.rounds[Self.key(tournamentID, round)] = play
        }
        saveMe()
    }

    func submit(_ response: QuestionResponse, for question: TournamentQuestion, in tournamentID: UUID, round: Int) {
        updateMyRound(tournamentID, round) { play in
            if play.responses[question.id] == nil { play.responses[question.id] = response }
        }
    }

    /// When this question was first shown to you; saved the first time it is asked for.
    func questionStart(for questionID: UUID, in tournamentID: UUID, round: Int) -> Date {
        if let started = roundPlay(in: tournamentID, round: round).startedAt[questionID] { return started }
        let now = Date()
        updateMyRound(tournamentID, round) { play in
            if play.startedAt[questionID] == nil { play.startedAt[questionID] = now }
        }
        return now
    }

    /// Moves to the next question of the round. Returns true when this call finished the round.
    @discardableResult
    func advance(in tournamentID: UUID, round: Int, questionCount: Int) -> Bool {
        var finishedNow = false
        updateMyRound(tournamentID, round) { play in
            play.currentIndex += 1
            if play.currentIndex >= questionCount && !play.isFinished {
                play.isFinished = true
                finishedNow = true
            }
        }
        return finishedNow
    }

    // MARK: Scores and standings

    func score(of playerID: String, in round: TournamentRound, of tournament: Tournament) -> RoundScore {
        let play = roundPlay(for: playerID, in: tournament.id, round: round.number)
        let limit = Double(tournament.secondsPerQuestion)
        var score = RoundScore(isFinished: play.isFinished)
        for question in tournament.questions(in: round) {
            guard let response = play.responses[question.id] else { score.seconds += limit; continue }
            score.answered += 1
            if question.isCorrect(response) { score.correct += 1 }
            let start = play.startedAt[question.id] ?? response.answeredAt
            score.seconds += response.isEmpty ? limit : min(max(0, response.answeredAt.timeIntervalSince(start)), limit)
        }
        return score
    }

    /// Best first: most correct, then fastest, then a fair coin flip that is the same on every phone.
    func ranking(of group: MatchGroup, in round: TournamentRound, of tournament: Tournament) -> [String] {
        if let saved = group.ranking { return saved }
        let scores = Dictionary(uniqueKeysWithValues: group.playerIDs.map { ($0, score(of: $0, in: round, of: tournament)) })
        return group.playerIDs.sorted { a, b in
            let sa = scores[a] ?? RoundScore(), sb = scores[b] ?? RoundScore()
            if sa.correct != sb.correct { return sa.correct > sb.correct }
            if sa.seconds != sb.seconds { return sa.seconds < sb.seconds }
            let seed = "\(tournament.id)#\(round.number)"
            return TournamentQuestion.stableHash(a + seed) < TournamentQuestion.stableHash(b + seed)
        }
    }

    /// Everyone in the draw, 1st place first. Players knocked out later rank above players
    /// knocked out earlier; within a round, by their place in their group, then by score.
    func standings(for tournament: Tournament) -> [Standing] {
        var rows: [(id: String, reached: Int, position: Int, last: RoundScore, correct: Int, answered: Int, stillIn: Bool)] = []

        for id in tournament.bracketPlayerIDs {
            guard let last = tournament.rounds.last(where: { $0.playerIDs.contains(id) }),
                  let group = last.group(of: id) else { continue }
            let position = ranking(of: group, in: last, of: tournament).firstIndex(of: id) ?? 0
            var correct = 0, answered = 0
            for round in tournament.rounds where round.playerIDs.contains(id) {
                let s = score(of: id, in: round, of: tournament)
                correct += s.correct
                answered += s.answered
            }
            let stillIn = !tournament.isComplete && last.number == tournament.rounds.count
                && (!last.isClosed || group.winnerID == id)
            rows.append((id, last.number, position, score(of: id, in: last, of: tournament), correct, answered, stillIn))
        }

        rows.sort { a, b in
            if a.reached != b.reached { return a.reached > b.reached }
            if a.position != b.position { return a.position < b.position }
            if a.last.correct != b.last.correct { return a.last.correct > b.last.correct }
            if a.last.seconds != b.last.seconds { return a.last.seconds < b.last.seconds }
            if a.correct != b.correct { return a.correct > b.correct }
            return name(of: a.id) < name(of: b.id)
        }

        return rows.enumerated().map { index, row in
            Standing(playerID: row.id, name: name(of: row.id), correct: row.correct, answered: row.answered,
                     rank: index + 1, roundReached: row.reached, isStillIn: row.stillIn,
                     isYou: row.id == currentUserID)
        }
    }

    func status(in tournament: Tournament, at now: Date = Date()) -> BracketStatus {
        guard let me = currentUserID else { return .notJoined }
        if tournament.removedPlayerIDs.contains(me) { return .removed }
        guard tournament.hasStarted else { return isJoined(tournament) ? .waitingForDraw : .notJoined }
        guard tournament.bracketPlayerIDs.contains(me) else { return isJoined(tournament) ? .notInDraw : .notJoined }

        let place = standings(for: tournament).first { $0.isYou }?.rank ?? 0
        if tournament.isComplete { return .finished(place: place) }
        guard let round = tournament.rounds.last(where: { $0.playerIDs.contains(me) }),
              let group = round.group(of: me) else { return .notInDraw }

        if round.isClosed {
            return group.winnerID == me ? .advanced(round) : .eliminated(round, place: place)
        }
        if now < round.startedAt { return .upcoming(round, group) }
        return roundPlay(in: tournament.id, round: round.number).isFinished
            ? .waitingForGroup(round, group) : .playing(round, group)
    }

    // MARK: Running the bracket (admin / host)

    /// Draws round 1 from everyone who joined and starts it now.
    func startTournament(_ tournament: Tournament) throws {
        guard let i = index(of: tournament.id) else { return }
        guard !tournaments[i].isCancelled, !tournaments[i].isComplete else { throw TournamentError.locked }
        guard !tournaments[i].hasStarted else { throw TournamentError.alreadyStarted }
        guard !tournaments[i].questions.isEmpty else { throw TournamentError.noQuestions }
        let ids = joinedPlayerIDs(in: tournaments[i])
        guard !ids.isEmpty else { throw TournamentError.noPlayers }

        let now = Date()
        if tournaments[i].startsAt > now { tournaments[i].startsAt = now }   // starting early closes joining
        tournaments[i].rounds = [makeRound(i, number: 1, players: ids, startAt: now)]
        save(tournament.id)
    }

    /// Saves every group's result. The winners are drawn into the next round, which starts
    /// after a short break; closing the final finishes the tournament.
    func closeRound(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), !tournaments[i].isComplete,
              let r = tournaments[i].rounds.indices.last, !tournaments[i].rounds[r].isClosed else { return }
        closeRound(i, r)
        let round = tournaments[i].rounds[r]
        let winners = round.groups.compactMap(\.winnerID)
        if round.isFinal || winners.count <= 1 {
            tournaments[i].isComplete = true
        } else {
            tournaments[i].rounds.append(makeRound(i, number: round.number + 1, players: winners,
                                                   startAt: Date().addingTimeInterval(15)))
        }
        save(tournament.id)
    }

    private func closeRound(_ i: Int, _ r: Int) {
        let t = tournaments[i], round = t.rounds[r]
        for g in round.groups.indices {
            tournaments[i].rounds[r].groups[g].ranking = ranking(of: round.groups[g], in: round, of: t)
        }
        tournaments[i].rounds[r].isClosed = true
        tournaments[i].rounds[r].closesAt = min(round.closesAt, Date())
    }

    /// Ends the tournament now: the current round is scored (or dropped if it hasn't begun)
    /// and the standings become final.
    func finishNow(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), tournaments[i].hasStarted, !tournaments[i].isComplete else { return }
        if let r = tournaments[i].rounds.indices.last, !tournaments[i].rounds[r].isClosed {
            if tournaments[i].rounds[r].startedAt > Date() && r > 0 {
                tournaments[i].rounds.removeLast()
            } else {
                closeRound(i, r)
            }
        }
        tournaments[i].isComplete = true
        save(tournament.id)
    }

    /// Run every second on the admin's phone while a tournament screen is open: starts
    /// at the scheduled time and closes each round when time is up or everyone is done.
    func autoAdvance(_ tournament: Tournament, now: Date = Date()) {
        guard let t = self.tournament(tournament.id), !t.isCancelled, !t.isComplete else { return }
        if !t.hasStarted {
            if t.currentPhase == .live, !t.questions.isEmpty, !joinedPlayerIDs(in: t).isEmpty {
                try? startTournament(t)
            }
            return
        }
        guard let round = t.openRound, now >= round.startedAt else { return }
        let mustPlay = round.groups.filter { !$0.isBye }.flatMap(\.playerIDs)
        let required = mustPlay.isEmpty ? round.playerIDs : mustPlay
        let everyoneDone = required.allSatisfy { score(of: $0, in: round, of: t).isFinished }
        if now >= round.closesAt || everyoneDone { closeRound(t) }
    }

    func autoAdvanceAll(now: Date = Date()) {
        for t in tournaments where t.currentPhase == .live { autoAdvance(t, now: now) }
    }

    private func makeRound(_ i: Int, number: Int, players: [String], startAt: Date) -> TournamentRound {
        let t = tournaments[i]
        let used = Set(t.rounds.flatMap(\.questionIDs))
        var picked = Array(t.questions.filter { !used.contains($0.id) }.prefix(t.questionsPerRound))
        if picked.count < t.questionsPerRound {      // out of fresh questions: reuse some
            let extra = t.questions.filter { used.contains($0.id) }.shuffled()
            picked += extra.prefix(t.questionsPerRound - picked.count)
        }
        return TournamentRound(number: number,
                               questionIDs: picked.map(\.id),
                               groups: BracketDraw.groups(for: players, size: t.groupSize),
                               startedAt: startAt,
                               closesAt: startAt.addingTimeInterval(Double(t.roundSeconds)))
    }

    // MARK: Admin actions

    func add(_ tournament: Tournament) {
        tournaments.append(tournament)
        save(tournament.id)
    }

    /// Cancelling keeps the record. Every account that joined sees a notice (see `notices`).
    func cancel(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), !tournaments[i].isCancelled else { return }
        tournaments[i].isCancelled = true
        save(tournament.id)
    }

    /// Before the draw only: the player won't be put in a group.
    func removePlayer(_ playerID: String, from tournament: Tournament) throws {
        guard let i = index(of: tournament.id) else { return }
        guard !tournaments[i].hasStarted else { throw TournamentError.alreadyStarted }
        if !tournaments[i].removedPlayerIDs.contains(playerID) { tournaments[i].removedPlayerIDs.append(playerID) }
        refreshCount(i)
        save(tournament.id)
    }

    func restorePlayer(_ playerID: String, to tournament: Tournament) {
        guard let i = index(of: tournament.id) else { return }
        tournaments[i].removedPlayerIDs.removeAll { $0 == playerID }
        refreshCount(i)
        save(tournament.id)
    }

    /// Admin: players who joined but were removed (so they can be put back).
    func removedPlayers(in tournament: Tournament) -> [String] {
        tournament.removedPlayerIDs.filter { players[$0]?.joinedIDs.contains(tournament.id) == true }
    }

    func setCapacity(_ value: Int, for tournament: Tournament) throws {
        guard let i = index(of: tournament.id) else { return }
        let joined = tournaments[i].participantCount
        guard value >= max(1, joined) else { throw TournamentError.capacityTooLow(joined) }
        tournaments[i].capacity = value
        save(tournament.id)
    }

    /// Admin: changes the details of a tournament that hasn't started yet (Feature 13).
    func updateDetails(of tournament: Tournament, title: String, summary: String,
                       startsAt: Date, durationMinutes: Int, minLevel: Int, maxLevel: Int,
                       groupSize: Int, questionsPerRound: Int, secondsPerQuestion: Int) throws {
        guard let i = index(of: tournament.id) else { return }
        let phase = tournaments[i].currentPhase
        guard (phase == .upcoming || phase == .lobbyOpen) && !tournaments[i].hasStarted else { throw TournamentError.locked }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { throw TournamentError.invalidQuestion("Give the tournament a title.") }
        guard startsAt > Date() else { throw TournamentError.invalidQuestion("Pick a start time in the future.") }
        tournaments[i].title = cleanTitle
        tournaments[i].summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        tournaments[i].startsAt = startsAt
        tournaments[i].durationMinutes = max(5, durationMinutes)
        tournaments[i].minLevel = min(minLevel, maxLevel)
        tournaments[i].maxLevel = max(minLevel, maxLevel)
        tournaments[i].groupSize = min(4, max(2, groupSize))
        tournaments[i].questionsPerRound = max(1, questionsPerRound)
        tournaments[i].secondsPerQuestion = max(5, secondsPerQuestion)
        save(tournament.id)
    }

    func reschedule(_ tournament: Tournament, to date: Date) {
        guard let i = index(of: tournament.id) else { return }
        tournaments[i].startsAt = date
        save(tournament.id)
    }

    // MARK: Questions (admin)

    /// Checks a question of any type and tidies it up. Throws a message the editor can show.
    static func validated(_ question: TournamentQuestion) throws -> TournamentQuestion {
        var q = question
        let trim = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
        q.text = trim(q.text)
        guard !q.text.isEmpty else { throw TournamentError.invalidQuestion("Write the question first.") }

        switch q.kind {
        case .trueFalse:
            q.options = ["True", "False"]
            guard (0...1).contains(q.correctIndex) else { throw TournamentError.invalidQuestion("Pick True or False.") }
        case .multipleChoice:
            let kept = q.options.enumerated().map { ($0.offset, trim($0.element)) }.filter { !$0.1.isEmpty }
            guard kept.count >= 2 else { throw TournamentError.invalidQuestion("Add at least two answer options.") }
            guard let newCorrect = kept.firstIndex(where: { $0.0 == q.correctIndex }) else {
                throw TournamentError.invalidQuestion("Mark a correct answer that has text.")
            }
            q.options = kept.map(\.1)
            q.correctIndex = newCorrect
        case .multiSelect:
            let kept = q.options.enumerated().map { ($0.offset, trim($0.element)) }.filter { !$0.1.isEmpty }
            guard kept.count >= 2 else { throw TournamentError.invalidQuestion("Add at least two answer options.") }
            let correct = kept.indices.filter { q.correctIndices.contains(kept[$0].0) }
            guard !correct.isEmpty else { throw TournamentError.invalidQuestion("Tick at least one correct answer.") }
            q.options = kept.map(\.1)
            q.correctIndices = correct
        case .fillBlank:
            q.acceptedAnswers = q.acceptedAnswers.map(trim).filter { !$0.isEmpty }
            guard !q.acceptedAnswers.isEmpty else { throw TournamentError.invalidQuestion("Type the answer that fills the blank.") }
            if !q.text.contains(TournamentQuestion.blank) { q.text += " \(TournamentQuestion.blank)" }
            q.options = []
        case .ordering:
            q.options = q.options.map(trim).filter { !$0.isEmpty }
            guard q.options.count >= 2 else { throw TournamentError.invalidQuestion("Add at least two items to put in order.") }
            guard Set(q.options.map { $0.lowercased() }).count == q.options.count else {
                throw TournamentError.invalidQuestion("Each item needs to be different.")
            }
        }
        return q
    }

    /// Adds the question, or updates it if one with the same id already exists.
    func saveQuestion(_ question: TournamentQuestion, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]), !tournaments[i].isUsed(question) else { throw TournamentError.locked }
        let q = try Self.validated(question)
        if let j = tournaments[i].questions.firstIndex(where: { $0.id == q.id }) {
            tournaments[i].questions[j] = q
        } else {
            tournaments[i].questions.append(q)
        }
        save(tournamentID)
    }

    /// Adds several at once (e.g. from the question bank).
    func addQuestions(_ questions: [TournamentQuestion], to tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }
        tournaments[i].questions += try questions.map { try Self.validated($0) }
        save(tournamentID)
    }

    func duplicateQuestion(_ question: TournamentQuestion, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }
        var copy = question
        copy.id = UUID()
        let at = (tournaments[i].questions.firstIndex { $0.id == question.id } ?? tournaments[i].questions.count - 1) + 1
        tournaments[i].questions.insert(copy, at: min(at, tournaments[i].questions.count))
        save(tournamentID)
    }

    func deleteQuestions(at offsets: IndexSet, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]),
              !offsets.contains(where: { tournaments[i].isUsed(tournaments[i].questions[$0]) }) else {
            throw TournamentError.invalidQuestion("Questions already played in a round can't be deleted.")
        }
        tournaments[i].questions.remove(atOffsets: offsets)
        save(tournamentID)
    }

    func moveQuestions(from source: IndexSet, to destination: Int, in tournamentID: UUID) throws {
        guard let i = index(of: tournamentID) else { return }
        guard canEditQuestions(tournaments[i]) else { throw TournamentError.locked }
        tournaments[i].questions.move(fromOffsets: source, toOffset: destination)
        save(tournamentID)
    }

    // MARK: Notices

    /// Only real events: a tournament *you* joined that an organizer cancelled, not yet acknowledged.
    var notices: [TournamentNotice] {
        guard let me else { return [] }
        return tournaments
            .filter { $0.isCancelled && me.joinedIDs.contains($0.id) && !me.seenCancellations.contains($0.id) }
            .map { TournamentNotice(id: $0.id, tournamentTitle: $0.title,
                                    message: "The organizer cancelled this tournament, so your place has been released.") }
    }

    func markSeen(_ notice: TournamentNotice) {
        guard me?.seenCancellations.contains(notice.id) == false else { return }
        updateMe { $0.seenCancellations.insert(notice.id) }
        saveMe()
    }

    // MARK: Results

    /// Real results: everyone in the draw, placed 1st, 2nd, 3rd… No simulated learners.
    func results(for tournament: Tournament) -> TournamentResults {
        var accuracy: [(label: String, value: Double)] = []
        for round in tournament.rounds {
            for (n, question) in tournament.questions(in: round).enumerated() {
                let answers = round.playerIDs.compactMap {
                    roundPlay(for: $0, in: tournament.id, round: round.number).responses[question.id]
                }
                guard !answers.isEmpty else { continue }
                let right = answers.filter { question.isCorrect($0) }.count
                accuracy.append(("R\(round.number)·Q\(n + 1)", Double(right) / Double(answers.count)))
            }
        }
        return TournamentResults(standings: standings(for: tournament), accuracyPerQuestion: accuracy)
    }

    // MARK: Saving (Firestore + a copy on the phone)

    private struct Snapshot: Codable {
        var tournaments: [Tournament]
        var players: [String: PlayerEntry]
    }

    private var db: Firestore? { FirebaseApp.app() != nil ? Firestore.firestore() : nil }

    /// Saves one tournament online (admin changes) and the phone copy.
    private func save(_ tournamentID: UUID) {
        saveLocal()
        guard let db, let tournament = tournament(tournamentID), let json = Self.json(tournament) else { return }
        db.collection("tournaments").document(tournamentID.uuidString)
            .setData(["json": json, "updatedAt": FieldValue.serverTimestamp()]) { [weak self] error in
                MainActor.assumeIsolated { self?.report(error) }
            }
    }

    /// Saves the signed-in player's joins and answers online and the phone copy.
    private func saveMe() {
        saveLocal()
        guard let db, let id = currentUserID, id == Auth.auth().currentUser?.uid,
              let entry = players[id], let json = Self.json(entry) else { return }
        db.collection("tournamentPlayers").document(id)
            .setData(["json": json, "updatedAt": FieldValue.serverTimestamp()]) { [weak self] error in
                MainActor.assumeIsolated { self?.report(error) }
            }
    }

    private func saveLocal() {
        let snapshot = Snapshot(tournaments: tournaments, players: players)
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() {
        // Remove the old sample data (v2) so it never shows up again.
        UserDefaults.standard.removeObject(forKey: "braintrace.tournaments.v2")

        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        tournaments = snapshot.tournaments
        players = snapshot.players
    }

    // MARK: Following Firestore

    /// Follows every tournament and every player's progress. Called once someone is signed in.
    private func startListening() {
        guard tournamentListener == nil, let db, Auth.auth().currentUser != nil else { return }

        tournamentListener = db.collection("tournaments").addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard error == nil, let snapshot else { self.listenFailed(error); return }
                let remote = snapshot.documents.compactMap { document in
                    (document.data()["json"] as? String).flatMap { Self.decode(Tournament.self, from: $0) }
                }
                self.uploadLocalOnce(remote: remote)
                let remoteIDs = Set(remote.map(\.id))
                // Keep tournaments created on this phone that are still on their way up.
                self.tournaments = remote + self.tournaments.filter { !remoteIDs.contains($0.id) && self.pendingUpload.contains($0.id) }
                self.refreshAllCounts()
                self.syncError = nil
                self.saveLocal()
            }
        }

        playerListener = db.collection("tournamentPlayers").addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard error == nil, let snapshot else { self.listenFailed(error); return }
                var remote: [String: PlayerEntry] = [:]
                for document in snapshot.documents {
                    if let json = document.data()["json"] as? String,
                       let entry = Self.decode(PlayerEntry.self, from: json) {
                        remote[document.documentID] = entry
                    }
                }
                // Your own entry: if Firestore has none yet, send the one saved on this phone.
                if let id = self.currentUserID, remote[id] == nil, let mine = self.players[id] {
                    remote[id] = mine
                    self.players = remote
                    self.saveMe()
                } else {
                    self.players = remote
                }
                self.refreshAllCounts()
                self.saveLocal()
            }
        }
    }

    /// Tournaments made on this phone before they were shared online.
    @ObservationIgnored private var pendingUpload: Set<UUID> = []
    @ObservationIgnored private let uploadedKey = "braintrace.tournaments.uploaded"

    /// The first time this phone connects, tournaments that only existed here are sent online.
    private func uploadLocalOnce(remote: [Tournament]) {
        guard !UserDefaults.standard.bool(forKey: uploadedKey) else { return }
        UserDefaults.standard.set(true, forKey: uploadedKey)
        let remoteIDs = Set(remote.map(\.id))
        for tournament in tournaments where !remoteIDs.contains(tournament.id) {
            pendingUpload.insert(tournament.id)
            save(tournament.id)
        }
    }

    private func listenFailed(_ error: Error?) {
        tournamentListener?.remove(); tournamentListener = nil
        playerListener?.remove(); playerListener = nil
        report(error)
    }

    private func report(_ error: Error?) {
        guard let error else { return }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain,
           FirestoreErrorCode.Code(rawValue: nsError.code) == .permissionDenied {
            syncError = "Tournaments aren't shared online yet. Add the \"tournaments\" rules in the Firebase console."
        } else {
            syncError = "Offline: showing tournaments saved on this phone."
        }
    }

    /// Try again (e.g. when the Tournaments screen opens).
    func retrySync() {
        if tournamentListener == nil, currentUserID != nil { startListening() }
    }

    private static func json<T: Encodable>(_ value: T) -> String? {
        (try? JSONEncoder().encode(value)).flatMap { String(data: $0, encoding: .utf8) }
    }

    private static func decode<T: Decodable>(_ type: T.Type, from json: String) -> T? {
        json.data(using: .utf8).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}
