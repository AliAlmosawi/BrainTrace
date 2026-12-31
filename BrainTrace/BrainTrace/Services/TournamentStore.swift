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
//    tournaments/{id}        = { json: <Tournament>, updatedAt, startsAt }   (admins create / edit / cancel;
//                              players who joined move it on after the start, if no admin does)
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
    case notEnoughPlayers, noQuestions, alreadyStarted

    var errorDescription: String? {
        switch self {
        case .closed: "This tournament isn't open for joining."
        case .full: "This tournament is full."
        case .locked: "This can't be changed any more: the tournament has started or finished."
        case .capacityTooLow(let joined):
            joined > 0 ? "\(joined.counted("learner")) already joined, so places can't go below that."
                       : "There must be at least 1 place."
        case .invalidQuestion(let reason): reason
        case .notEnoughPlayers: "At least \(Tournament.minimumPlayers) players have to join before it can start."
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
        /// Tournaments whose "has started" pop-up was already shown.
        var seenStarts: Set<UUID> = []
        /// The schedule the player last saw, keyed by tournament id (see `scheduleKey`).
        var seenSchedules: [String: String] = [:]

        init(name: String) { self.name = name }

        enum CodingKeys: String, CodingKey {
            case name, joinedIDs, attempts, seenCancellations, rounds, seenStarts, seenSchedules
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Player"
            joinedIDs = try c.decodeIfPresent(Set<UUID>.self, forKey: .joinedIDs) ?? []
            attempts = (try? c.decodeIfPresent([UUID: Attempt].self, forKey: .attempts)) ?? [:]
            seenCancellations = try c.decodeIfPresent(Set<UUID>.self, forKey: .seenCancellations) ?? []
            rounds = (try? c.decodeIfPresent([String: RoundPlay].self, forKey: .rounds)) ?? [:]
            seenStarts = try c.decodeIfPresent(Set<UUID>.self, forKey: .seenStarts) ?? []
            seenSchedules = try c.decodeIfPresent([String: String].self, forKey: .seenSchedules) ?? [:]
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

        let schedule = Self.scheduleKey(tournaments[i])
        updateMe {
            $0.joinedIDs.insert(tournament.id)
            $0.seenSchedules[tournament.id.uuidString] = schedule
        }
        refreshCount(i)
        saveMe()
        // Ask once for notifications so the player hears about changes and the start.
        Task {
            await TournamentNotifier.requestPermission()
            await rescheduleStartAlerts()
        }
    }

    /// Updates the "starting now" alerts for the tournaments this player joined.
    func rescheduleStartAlerts() async {
        let joined = joinedIDs
        await TournamentNotifier.scheduleStarts(for: tournaments, isJoined: { joined.contains($0.id) },
                                                me: currentUserID)
    }

    /// Only before the groups are drawn: after that your place in the bracket stays.
    func leave(_ tournament: Tournament) {
        guard let i = index(of: tournament.id), isJoined(tournament), !tournaments[i].hasStarted else { return }
        updateMe { $0.joinedIDs.remove(tournament.id) }
        refreshCount(i)
        saveMe()
        Task { await rescheduleStartAlerts() }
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
        // Too late: the round has closed (1 second of grace for the answer handed in at the bell).
        guard let open = tournament(tournamentID)?.rounds.first(where: { $0.number == round }),
              !open.isClosed, Date() <= open.closesAt.addingTimeInterval(1) else { return }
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
            let start = play.startedAt[question.id] ?? response.answeredAt
            let taken = response.isEmpty ? limit : min(max(0, response.answeredAt.timeIntervalSince(start)), limit)
            score.seconds += taken
            if question.isCorrect(response) {
                score.correct += 1
                score.points += TournamentQuestion.points(correct: true, seconds: taken, limit: limit)
            }
        }
        return score
    }

    /// Points one answer earned (for the "+87 points" after each question).
    func points(for question: TournamentQuestion, in tournament: Tournament, round: Int, playerID: String? = nil) -> Int {
        let play = roundPlay(for: playerID, in: tournament.id, round: round)
        guard let response = play.responses[question.id], question.isCorrect(response) else { return 0 }
        let start = play.startedAt[question.id] ?? response.answeredAt
        return TournamentQuestion.points(correct: true, seconds: response.answeredAt.timeIntervalSince(start),
                                         limit: Double(tournament.secondsPerQuestion))
    }

    /// Best first: most points, then most correct, then fastest, then a fair coin flip
    /// that is the same on every phone.
    func ranking(of group: MatchGroup, in round: TournamentRound, of tournament: Tournament) -> [String] {
        if let saved = group.ranking { return saved }
        let scores = Dictionary(uniqueKeysWithValues: group.playerIDs.map { ($0, score(of: $0, in: round, of: tournament)) })
        return group.playerIDs.sorted { a, b in
            let sa = scores[a] ?? RoundScore(), sb = scores[b] ?? RoundScore()
            if sa.points != sb.points { return sa.points > sb.points }
            if sa.correct != sb.correct { return sa.correct > sb.correct }
            if sa.seconds != sb.seconds { return sa.seconds < sb.seconds }
            let seed = "\(tournament.id)#\(round.number)"
            return TournamentQuestion.stableHash(a + seed) < TournamentQuestion.stableHash(b + seed)
        }
    }

    /// Everyone in the draw, 1st place first. Players knocked out later rank above players
    /// knocked out earlier; within a round, by their place in their group, then by score.
    func standings(for tournament: Tournament) -> [Standing] {
        var rows: [(id: String, reached: Int, position: Int, last: RoundScore, correct: Int, answered: Int,
                    points: Int, stillIn: Bool)] = []

        for id in tournament.bracketPlayerIDs {
            guard let last = tournament.rounds.last(where: { $0.playerIDs.contains(id) }),
                  let group = last.group(of: id) else { continue }
            let position = ranking(of: group, in: last, of: tournament).firstIndex(of: id) ?? 0
            var correct = 0, answered = 0, points = 0
            for round in tournament.rounds where round.playerIDs.contains(id) {
                let s = score(of: id, in: round, of: tournament)
                correct += s.correct
                answered += s.answered
                points += s.points
            }
            let stillIn = !tournament.isComplete && last.number == tournament.rounds.count
                && (!last.isClosed || group.winnerID == id)
            rows.append((id, last.number, position, score(of: id, in: last, of: tournament),
                         correct, answered, points, stillIn))
        }

        rows.sort { a, b in
            if a.reached != b.reached { return a.reached > b.reached }
            if a.position != b.position { return a.position < b.position }
            if a.last.points != b.last.points { return a.last.points > b.last.points }
            if a.last.correct != b.last.correct { return a.last.correct > b.last.correct }
            if a.last.seconds != b.last.seconds { return a.last.seconds < b.last.seconds }
            if a.points != b.points { return a.points > b.points }
            return name(of: a.id) < name(of: b.id)
        }

        // Knockout places: the final decides 1st, 2nd, 3rd…; everyone knocked out in the
        // same round shares the next block of places (e.g. out in round 1 of 16 → 9th–16th).
        let lastRound = tournament.rounds.last
        let finalDecided = tournament.isComplete && lastRound?.isFinal == true
        func roundTitle(_ number: Int) -> String {
            tournament.rounds.first { $0.number == number }.map { tournament.roundName($0).lowercased() } ?? "round \(number)"
        }

        return rows.enumerated().map { index, row in
            let placeText: String, resultText: String
            if row.stillIn {
                placeText = "–"
                resultText = "Still in · \(roundTitle(row.reached))"
            } else if finalDecided && row.reached == lastRound?.number {
                placeText = ordinal(index + 1)
                resultText = index == 0 ? "Champion" : index == 1 ? "Runner-up" : "\(ordinal(index + 1)) in the final"
            } else {
                let from = rows.filter { $0.reached > row.reached }.count + 1
                let to = from + rows.filter { $0.reached == row.reached }.count - 1
                placeText = from == to ? ordinal(from) : "\(ordinal(from))–\(ordinal(to))"
                resultText = "Out in \(roundTitle(row.reached))"
            }
            return Standing(playerID: row.id, name: name(of: row.id), correct: row.correct, answered: row.answered,
                            rank: index + 1, roundReached: row.reached, isStillIn: row.stillIn,
                            isYou: row.id == currentUserID, points: row.points,
                            placeText: placeText, resultText: resultText)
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
    /// `saving: false` only works out the result, for a player's phone (see `advanceAsPlayer`).
    func startTournament(_ tournament: Tournament, saving: Bool = true) throws {
        guard let i = index(of: tournament.id) else { return }
        guard !tournaments[i].isCancelled, !tournaments[i].isComplete else { throw TournamentError.locked }
        guard !tournaments[i].hasStarted else { throw TournamentError.alreadyStarted }
        guard !tournaments[i].questions.isEmpty else { throw TournamentError.noQuestions }
        let ids = joinedPlayerIDs(in: tournaments[i])
        guard ids.count >= Tournament.minimumPlayers else { throw TournamentError.notEnoughPlayers }

        let now = Date()
        if tournaments[i].startsAt > now { tournaments[i].startsAt = now }   // starting early closes joining
        tournaments[i].rounds = [makeRound(i, number: 1, players: ids, startAt: now)]
        if saving { save(tournament.id) }
    }

    /// Saves every group's result. The winners are drawn into the next round, which starts
    /// after a short break; closing the final finishes the tournament.
    func closeRound(_ tournament: Tournament, saving: Bool = true) {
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
        if saving { save(tournament.id) }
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

    /// What the tournament is ready for: the draw, or closing the open round because its time is
    /// up or everyone is done. `lag` makes some phones wait longer, so others can go first.
    private func isDue(_ t: Tournament, now: Date, lag: TimeInterval) -> Bool {
        guard !t.isCancelled, !t.isComplete else { return false }
        guard t.hasStarted else {
            return t.phase(at: now) == .live && now >= t.startsAt.addingTimeInterval(lag) && !t.questions.isEmpty
                && joinedPlayerIDs(in: t).count >= Tournament.minimumPlayers
        }
        guard let round = t.openRound, now >= round.startedAt else { return false }
        if now >= round.closesAt.addingTimeInterval(lag) { return true }
        let mustPlay = round.groups.filter { !$0.isBye }.flatMap(\.playerIDs)
        let required = mustPlay.isEmpty ? round.playerIDs : mustPlay
        let key = Self.key(t.id, round.number)
        guard required.allSatisfy({ score(of: $0, in: round, of: t).isFinished }) else {
            everyoneDoneSince[key] = nil
            return false
        }
        let since = everyoneDoneSince[key] ?? now
        everyoneDoneSince[key] = since
        return now >= since.addingTimeInterval(lag)
    }

    /// When this phone first saw that everyone had finished a round.
    @ObservationIgnored private var everyoneDoneSince: [String: Date] = [:]

    /// Run every second while the app is open on an admin's phone. The admin who made the
    /// tournament goes first; other admins step in 5 seconds later.
    func autoAdvance(_ tournament: Tournament, now: Date = Date()) {
        guard let t = self.tournament(tournament.id), !t.isCancelled, !t.isComplete else { return }
        if let round = t.openRound, now >= round.startedAt { playSimulatedPlayers(in: t, round: round, now: now) }
        let isMine = t.createdByID.isEmpty || t.createdByID == currentUserID
        guard isDue(t, now: now, lag: isMine ? 0 : 5) else { return }
        if t.hasStarted { closeRound(t) } else { try? startTournament(t) }
    }

    func autoAdvanceAll(now: Date = Date()) {
        for t in tournaments where t.currentPhase == .live { autoAdvance(t, now: now) }
    }

    // MARK: Running the bracket without an admin

    /// Tournaments this phone is working on right now, and when it may try one again.
    @ObservationIgnored private var advancing: Set<UUID> = []
    @ObservationIgnored private var nextTry: [UUID: Date] = [:]

    /// Players wait a little longer than admins, and not all equally long.
    private var playerLag: TimeInterval {
        7 + Double(TournamentQuestion.stableHash(currentUserID ?? "") % 4)
    }

    private func canHelpRun(_ t: Tournament) -> Bool {
        guard let me = currentUserID, !t.removedPlayerIDs.contains(me) else { return false }
        return t.hasStarted ? t.bracketPlayerIDs.contains(me) : isJoined(t)
    }

    /// Run every second on the phone of a player: if no admin's app is open, a player who
    /// joined starts the tournament on time and moves its rounds on. Nothing shows on screen.
    func autoAdvanceAsPlayer(now: Date = Date()) {
        guard db != nil else { return }
        for t in tournaments where t.phase(at: now) == .live && canHelpRun(t) && !localOnlyIDs.contains(t.id) {
            guard !advancing.contains(t.id), now >= nextTry[t.id] ?? .distantPast,
                  isDue(t, now: now, lag: playerLag) else { continue }
            advancing.insert(t.id)
            nextTry[t.id] = now.addingTimeInterval(5)
            Task {
                await advanceAsPlayer(t.id)
                advancing.remove(t.id)
            }
        }
    }

    /// One step, worked out from the newest data on the server. It's only saved if nobody else
    /// changed the tournament in the meantime, so two phones never both take the same step.
    private func advanceAsPlayer(_ id: UUID) async {
        guard let db else { return }
        let ref = db.collection("tournaments").document(id.uuidString)
        do {
            // Everyone's newest answers first: closing a round with old ones would be unfair.
            applyPlayers(try await db.collection("tournamentPlayers").getDocuments(source: .server).documents)
            guard let before = try await ref.getDocument(source: .server).data()?["json"] as? String,
                  let latest = Self.decode(Tournament.self, from: before),
                  canHelpRun(latest), let i = index(of: id) else { return }

            // Work it out on this phone's copy, then put the copy back: the server decides.
            let shown = tournaments[i]
            tournaments[i] = latest
            guard isDue(latest, now: Date(), lag: 0) else { tournaments[i] = shown; return }
            if latest.hasStarted { closeRound(latest, saving: false) } else { try? startTournament(latest, saving: false) }
            let after = Self.json(tournaments[i])
            tournaments[i] = shown
            guard let after else { return }

            _ = try await db.runTransaction { transaction, errorPointer in
                do {
                    let now = try transaction.getDocument(ref).data()?["json"] as? String
                    guard now == before else { return nil }      // another phone was first
                    transaction.updateData(["json": after, "updatedAt": FieldValue.serverTimestamp()], forDocument: ref)
                } catch {
                    errorPointer?.pointee = error as NSError
                }
                return nil
            }
        } catch {
            // Offline, or another phone is doing it: this phone tries again in a few seconds.
        }
    }

    // MARK: Simulated players (Testing mode)

    /// Pretend players for trying a tournament alone. They live only on this phone
    /// (never in Firestore) and answer each round by themselves.
    nonisolated static let simulatedPrefix = "sim-"
    nonisolated static func isSimulated(_ playerID: String) -> Bool { playerID.hasPrefix(simulatedPrefix) }
    private static let simulatedNames = ["Nova", "Atlas", "Pixel", "Echo", "Juniper", "Orbit", "Maple", "Comet",
                                         "Sage", "Blaze", "River", "Quartz", "Willow", "Rocket", "Indigo", "Clover"]

    var hasSimulatedPlayers: Bool { players.keys.contains(where: Self.isSimulated) }

    func simulatedPlayerCount(in tournament: Tournament) -> Int {
        joinedPlayerIDs(in: tournament).filter(Self.isSimulated).count
    }

    /// Adds up to `count` simulated players (stops when the tournament is full).
    func addSimulatedPlayers(_ count: Int, to tournament: Tournament) throws {
        guard let i = index(of: tournament.id) else { return }
        let phase = tournaments[i].currentPhase
        guard !tournaments[i].hasStarted, phase == .upcoming || phase == .lobbyOpen else { throw TournamentError.closed }
        let room = tournaments[i].capacity - joinedPlayerIDs(in: tournaments[i]).count
        guard room > 0 else { throw TournamentError.full }

        let used = players.count
        for n in 0..<min(count, room) {
            let id = "\(Self.simulatedPrefix)\(UUID().uuidString.prefix(8))"
            let base = Self.simulatedNames[(used + n) % Self.simulatedNames.count]
            var entry = PlayerEntry(name: "\(base) (sim)")
            entry.joinedIDs = [tournament.id]
            players[id] = entry
        }
        refreshCount(i)
        saveLocal()
    }

    #if DEBUG
    /// Previews only: you plus 7 simulated players, round 1 played (you won your duel),
    /// the semi-final under way. Kept offline, so previews never read or write Firestore.
    static func previewBracket(groupSize: Int = 2, youWin: Bool = true) -> TournamentStore {
        let store = TournamentStore()
        store.isOnline = false
        store.tournaments = []
        store.players = [:]
        store.setCurrentUser(id: "preview-me", name: "You")
        var t = Tournament(title: "Logic Clash", summary: "", sdg: "", topic: "Logic", subject: "Logic",
                           minLevel: 1, maxLevel: 4, secondsPerQuestion: 20, capacity: 8, participantCount: 0,
                           startsAt: Date().addingTimeInterval(600), durationMinutes: 60, inviteCode: "BTPRV",
                           groupSize: groupSize, questionsPerRound: 3)
        t.questions = (1...12).map {
            TournamentQuestion(kind: .trueFalse, text: "Statement \($0)", options: ["True", "False"], correctIndex: 0)
        }
        store.add(t)
        try? store.addSimulatedPlayers(7, to: t)
        try? store.join(t)
        try? store.startTournament(t)
        guard let round = store.tournament(t.id)?.openRound else { return store }
        for (n, q) in store.tournament(t.id)!.questions(in: round).enumerated() {
            _ = store.questionStart(for: q.id, in: t.id, round: 1)
            store.submit(QuestionResponse(choice: youWin || n == 0 ? 0 : 1), for: q, in: t.id, round: 1)
            store.advance(in: t.id, round: 1, questionCount: round.questionIDs.count)
        }
        store.autoAdvanceAll(now: Date().addingTimeInterval(120))
        return store
    }
    #endif

    /// Takes the simulated players out again (only before the draw).
    func removeSimulatedPlayers(from tournament: Tournament) {
        guard let i = index(of: tournament.id), !tournaments[i].hasStarted else { return }
        for id in players.keys where Self.isSimulated(id) {
            players[id]?.joinedIDs.remove(tournament.id)
            if players[id]?.joinedIDs.isEmpty == true { players[id] = nil }
        }
        refreshCount(i)
        saveLocal()
    }

    /// Each simulated player has a steady pace (2–6 s a question) and skill (40–89% right),
    /// and hands in the whole round once that time has passed.
    private func playSimulatedPlayers(in tournament: Tournament, round: TournamentRound, now: Date) {
        let questions = tournament.questions(in: round)
        guard !questions.isEmpty else { return }
        let key = Self.key(tournament.id, round.number)
        var changed = false

        for id in round.playerIDs where Self.isSimulated(id) {
            guard var entry = players[id], entry.rounds[key]?.isFinished != true else { continue }
            let seed = TournamentQuestion.stableHash(id)
            let pace = min(2 + Double(seed % 5), Double(max(1, tournament.secondsPerQuestion - 1)))
            guard now >= round.startedAt.addingTimeInterval(pace * Double(questions.count)) else { continue }
            let skill = 0.4 + Double(seed % 50) / 100

            var play = RoundPlay()
            for (n, question) in questions.enumerated() {
                let shownAt = round.startedAt.addingTimeInterval(pace * Double(n))
                let roll = Double(TournamentQuestion.stableHash("\(id)-\(question.id)") % 100) / 100
                var response = Self.simulatedAnswer(to: question, correct: roll < skill)
                response.answeredAt = shownAt.addingTimeInterval(pace)
                play.startedAt[question.id] = shownAt
                play.responses[question.id] = response
            }
            play.currentIndex = questions.count
            play.isFinished = true
            entry.rounds[key] = play
            players[id] = entry
            changed = true
        }
        if changed { saveLocal() }
    }

    private static func simulatedAnswer(to question: TournamentQuestion, correct: Bool) -> QuestionResponse {
        let count = max(question.options.count, 1)
        switch question.kind {
        case .multipleChoice, .trueFalse:
            return QuestionResponse(choice: correct ? question.correctIndex : (question.correctIndex + 1) % count)
        case .multiSelect:
            let wrong = question.options.indices.first { !question.correctIndices.contains($0) } ?? 0
            return QuestionResponse(choices: correct ? question.correctIndices.sorted() : [wrong])
        case .fillBlank:
            return QuestionResponse(text: correct ? (question.acceptedAnswers.first ?? "") : "not sure")
        case .ordering:
            return QuestionResponse(order: correct ? Array(question.options.indices) : question.shuffledOrder)
        }
    }

    private func makeRound(_ i: Int, number: Int, players: [String], startAt: Date) -> TournamentRound {
        let t = tournaments[i]
        let used = Set(t.rounds.flatMap(\.questionIDs))
        var picked = Array(t.questions.filter { !used.contains($0.id) }.prefix(t.questionsPerRound))
        if picked.count < t.questionsPerRound {      // out of fresh questions: reuse some
            let extra = t.questions.filter { used.contains($0.id) }.sorted {      // same on every phone
                TournamentQuestion.stableHash("\(number)\($0.id)") < TournamentQuestion.stableHash("\(number)\($1.id)")
            }
            picked += extra.prefix(t.questionsPerRound - picked.count)
        }
        return TournamentRound(number: number,
                               questionIDs: picked.map(\.id),
                               // Round 1 is random; later rounds keep the bracket order (branches).
                               groups: BracketDraw.groups(for: players, size: t.groupSize, keepOrder: number > 1,
                                                         seed: t.id.uuidString),
                               startedAt: startAt,
                               closesAt: startAt.addingTimeInterval(Double(t.roundSeconds)))
    }

    // MARK: Admin actions

    func add(_ tournament: Tournament) {
        var tournament = tournament
        // Remember which admin made it so "My events" can show only their own.
        if tournament.createdByID.isEmpty { tournament.createdByID = currentUserID ?? "" }
        tournaments.append(tournament)
        save(tournament.id)
    }

    // MARK: Clean-up

    /// Finished and cancelled tournaments are kept this many days after they end.
    static let keepDays = 30

    static func isExpired(_ tournament: Tournament, now: Date = Date()) -> Bool {
        let phase = tournament.phase(at: now)
        guard phase == .ended || phase == .cancelled else { return false }
        return now.timeIntervalSince(tournament.endsAt) > Double(keepDays) * 86_400
    }

    /// Removes tournaments that ended more than `keepDays` ago, here and online.
    private func removeExpired() {
        let expired = tournaments.filter { Self.isExpired($0) }
        guard !expired.isEmpty else { return }

        // Make sure the player's result is in their match history before it goes.
        for tournament in expired {
            TournamentHistory.recordIfFinished(tournament, store: self, player: PlayerStore.shared)
        }

        let ids = Set(expired.map(\.id))
        tournaments.removeAll { ids.contains($0.id) }

        // Tidy the signed-in player's own joins and answers for those tournaments.
        if let me = currentUserID, var entry = players[me] {
            let prefixes = ids.map { "\($0.uuidString)#" }
            entry.joinedIDs.subtract(ids)
            entry.seenCancellations.subtract(ids)
            entry.seenStarts.subtract(ids)
            for id in ids { entry.seenSchedules[id.uuidString] = nil }
            entry.attempts = entry.attempts.filter { !ids.contains($0.key) }
            entry.rounds = entry.rounds.filter { key, _ in !prefixes.contains { key.hasPrefix($0) } }
            players[me] = entry
            saveMe()
        } else {
            saveLocal()
        }

        // Online delete; ignored if the Firestore rules don't allow it for this account.
        guard let db else { return }
        for id in ids {
            db.collection("tournaments").document(id.uuidString).delete { _ in }
        }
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
        tournaments[i].capacity = min(value, Tournament.maxCapacity)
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
            guard !kept.map(\.1).hasRepeatedAnswer else { throw TournamentError.invalidQuestion("Two answers are the same.") }
            q.options = kept.map(\.1)
            q.correctIndex = newCorrect
        case .multiSelect:
            let kept = q.options.enumerated().map { ($0.offset, trim($0.element)) }.filter { !$0.1.isEmpty }
            guard kept.count >= 2 else { throw TournamentError.invalidQuestion("Add at least two answer options.") }
            let correct = kept.indices.filter { q.correctIndices.contains(kept[$0].0) }
            guard !correct.isEmpty else { throw TournamentError.invalidQuestion("Tick at least one correct answer.") }
            guard !kept.map(\.1).hasRepeatedAnswer else { throw TournamentError.invalidQuestion("Two answers are the same.") }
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

    /// What the player last saw of the schedule; a change shows the "Schedule changed" pop-up.
    static func scheduleKey(_ tournament: Tournament) -> String {
        "\(Int(tournament.startsAt.timeIntervalSince1970))|\(tournament.durationMinutes)"
    }

    /// Only real events in tournaments *you* joined, not yet acknowledged:
    /// cancelled, started (you're in the draw), or the schedule changed.
    var notices: [TournamentNotice] {
        guard let me, let myID = currentUserID else { return [] }
        return tournaments.compactMap { t -> TournamentNotice? in
            guard me.joinedIDs.contains(t.id), !t.removedPlayerIDs.contains(myID) else { return nil }

            if t.isCancelled {
                guard !me.seenCancellations.contains(t.id) else { return nil }
                return TournamentNotice(tournamentID: t.id, kind: .cancelled, tournamentTitle: t.title,
                                        message: "The organizer cancelled this tournament, so your place has been released.")
            }
            if t.hasStarted {
                guard !t.isComplete, !me.seenStarts.contains(t.id),
                      t.bracketPlayerIDs.contains(myID) else { return nil }
                return TournamentNotice(tournamentID: t.id, kind: .started, tournamentTitle: t.title,
                                        message: "The groups are drawn and round 1 is ready. Good luck!")
            }
            // Only for tournaments that haven't happened yet, and only when we know the old schedule.
            guard t.currentPhase != .ended,
                  let seen = me.seenSchedules[t.id.uuidString], seen != Self.scheduleKey(t) else { return nil }
            return TournamentNotice(tournamentID: t.id, kind: .rescheduled, tournamentTitle: t.title,
                                    message: "It now starts \(TournamentNotifier.whenText(t.startsAt)) and lasts \(t.durationMinutes) minutes.",
                                    scheduleKey: Self.scheduleKey(t))
        }
    }

    func markSeen(_ notice: TournamentNotice) {
        let id = notice.tournamentID
        switch notice.kind {
        case .cancelled:
            guard me?.seenCancellations.contains(id) == false else { return }
            updateMe { $0.seenCancellations.insert(id) }
        case .started:
            guard me?.seenStarts.contains(id) == false else { return }
            updateMe { $0.seenStarts.insert(id) }
        case .rescheduled:
            guard let key = notice.scheduleKey, me?.seenSchedules[id.uuidString] != key else { return }
            updateMe { $0.seenSchedules[id.uuidString] = key }
        }
        saveMe()
    }

    /// Tournaments joined before schedule tracking existed get their current schedule
    /// as the starting point, so only later changes show a pop-up.
    private func recordMissingSchedules() {
        guard let me else { return }
        let missing = tournaments.filter { me.joinedIDs.contains($0.id) && me.seenSchedules[$0.id.uuidString] == nil }
        guard !missing.isEmpty else { return }
        updateMe { entry in
            for t in missing { entry.seenSchedules[t.id.uuidString] = Self.scheduleKey(t) }
        }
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

    /// false for preview sample data: nothing is read from or written to Firestore.
    @ObservationIgnored private var isOnline = true

    private var db: Firestore? { isOnline && FirebaseApp.app() != nil ? Firestore.firestore() : nil }

    /// Saves one tournament online (admin changes) and the phone copy.
    private func save(_ tournamentID: UUID) {
        saveLocal()
        // Already refused by the server: keep it on this phone without asking again.
        guard !localOnlyIDs.contains(tournamentID) else { return }
        guard let db, let tournament = tournament(tournamentID), let json = Self.json(tournament) else { return }
        db.collection("tournaments").document(tournamentID.uuidString)
            .setData(["json": json, "updatedAt": FieldValue.serverTimestamp(),
                      // Read by the rules: from this moment players' phones may move it on.
                      "startsAt": Timestamp(date: tournament.startsAt)]) { [weak self] error in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if Self.isPermissionDenied(error) {
                        self.keepOnPhone(tournament)
                    } else {
                        self.report(error)
                    }
                }
            }
    }

    // MARK: Tournaments kept on this phone

    /// Tournaments the server refused to save (the account isn't an admin on the server,
    /// e.g. "View as Admin" in Testing mode). They stay on this phone so they can still be
    /// tried out with simulated players, instead of vanishing on the next sync.
    @ObservationIgnored private var localOnlyIDs: Set<UUID> = {
        let saved = UserDefaults.standard.stringArray(forKey: "braintrace.tournaments.localOnly") ?? []
        return Set(saved.compactMap(UUID.init(uuidString:)))
    }()

    func isLocalOnly(_ tournament: Tournament) -> Bool { localOnlyIDs.contains(tournament.id) }

    private static let localOnlyNotice = "This account isn't an admin on the server, so new tournaments are saved on this phone only. Other players won't see them until the account is added to \"admins\" in Firebase."

    private func keepOnPhone(_ tournament: Tournament) {
        localOnlyIDs.insert(tournament.id)
        UserDefaults.standard.set(localOnlyIDs.map(\.uuidString), forKey: "braintrace.tournaments.localOnly")
        // The sync may already have dropped it: put the latest copy back.
        if index(of: tournament.id) == nil { tournaments.append(tournament) }
        refreshAllCounts()
        saveLocal()
        syncError = Self.localOnlyNotice
    }

    @ObservationIgnored private var retriedLocalOnly = false

    /// Once per launch, offer the phone-only tournaments to the server again: if the account
    /// has since been added to "admins", they go online; if not, they're simply kept here.
    private func retryLocalOnlyOnce() {
        guard !retriedLocalOnly, !localOnlyIDs.isEmpty else { return }
        retriedLocalOnly = true
        let ids = localOnlyIDs.filter { index(of: $0) != nil }
        localOnlyIDs.subtract(ids)
        UserDefaults.standard.set(localOnlyIDs.map(\.uuidString), forKey: "braintrace.tournaments.localOnly")
        for id in ids {
            pendingUpload.insert(id)          // keep it through the next sync while it's on its way up
            save(id)
        }
    }

    private static func isPermissionDenied(_ error: Error?) -> Bool {
        guard let nsError = error as NSError? else { return false }
        return nsError.domain == FirestoreErrorDomain
            && FirestoreErrorCode.Code(rawValue: nsError.code) == .permissionDenied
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
        tournaments = snapshot.tournaments.filter { !Self.isExpired($0) }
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
                self.retryLocalOnlyOnce()
                let before = Dictionary(self.tournaments.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
                let joined = self.joinedIDs
                TournamentNotifier.announceChanges(old: before, new: remote,
                                                   isJoined: { joined.contains($0.id) },
                                                   me: self.currentUserID)
                let remoteIDs = Set(remote.map(\.id))
                // Keep tournaments created on this phone that are still on their way up.
                // Also keep the ones the server refused (saved on this phone only).
                self.tournaments = remote + self.tournaments.filter {
                    !remoteIDs.contains($0.id) && (self.pendingUpload.contains($0.id) || self.localOnlyIDs.contains($0.id))
                }
                self.refreshAllCounts()
                let hasLocalOnly = self.tournaments.contains { self.localOnlyIDs.contains($0.id) }
                self.syncError = hasLocalOnly ? Self.localOnlyNotice : nil
                self.saveLocal()
                self.removeExpired()
                self.recordMissingSchedules()
                Task { await self.rescheduleStartAlerts() }
            }
        }

        playerListener = db.collection("tournamentPlayers").addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard error == nil, let snapshot else { self.listenFailed(error); return }
                self.applyPlayers(snapshot.documents)
            }
        }
    }

    /// Takes in every player's joins and answers.
    private func applyPlayers(_ documents: [QueryDocumentSnapshot]) {
        // Simulated players only exist on this phone: keep them.
        let simulated = players.filter { Self.isSimulated($0.key) }
        var remote: [String: PlayerEntry] = [:]
        for document in documents {
            if let json = document.data()["json"] as? String,
               let entry = Self.decode(PlayerEntry.self, from: json) {
                remote[document.documentID] = entry
            }
        }
        // Your own entry: if Firestore has none yet, send the one saved on this phone.
        if let id = currentUserID, remote[id] == nil, let mine = players[id] {
            remote[id] = mine
            players = remote
            saveMe()
        } else {
            players = remote
        }
        for (id, entry) in simulated { players[id] = entry }
        refreshAllCounts()
        saveLocal()
        recordMissingSchedules()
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
            syncError = "Tournaments can't be updated right now. You're seeing what's saved on this phone."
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
