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
//    tournamentPlayers/{uid} = { json: <PlayerEntry>, updatedAt, seenAt }  (each player writes only
//                              their own; seenAt is renewed during a round, see "Lost connections")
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
    case wonByForfeit(TournamentRound, MatchGroup)      // everyone else in your group lost connection
    case forfeited(TournamentRound, MatchGroup)         // you lost connection for too long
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
        let isNewAccount = id != currentUserID
        currentUserID = id
        currentUserName = name
        if isNewAccount { appliedJSON = nil }
        // The planned alerts belong to the account that was signed in before.
        if isNewAccount, isOnline { Task { await rescheduleStartAlerts() } }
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
              !open.isClosed, !open.isForfeited(currentUserID ?? ""),
              Date() <= open.closesAt.addingTimeInterval(1) else { return }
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
    /// that is the same on every phone. Players who lost connection for good come last.
    func ranking(of group: MatchGroup, in round: TournamentRound, of tournament: Tournament) -> [String] {
        if let saved = group.ranking { return saved }
        let scores = Dictionary(uniqueKeysWithValues: group.playerIDs.map { ($0, score(of: $0, in: round, of: tournament)) })
        return group.playerIDs.sorted { a, b in
            if round.isForfeited(a) != round.isForfeited(b) { return round.isForfeited(b) }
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
        if round.isForfeited(me) { return .forfeited(round, group) }
        if round.winnerByForfeit(of: group) == me { return .wonByForfeit(round, group) }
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
        let matches = round.groups.filter { !$0.isBye }
        // Nobody waits for players who lost connection, or for a group that's already decided.
        let required = matches.isEmpty ? round.playerIDs
            : matches.filter { round.winnerByForfeit(of: $0) == nil }.flatMap(\.playerIDs)
                .filter { !round.isForfeited($0) }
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
        for t in tournaments where t.phase(at: now) == .live && canHelpRun(t) {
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
            try await replace(ref, before: before, after: after, in: db)
        } catch {
            // Offline, or another phone is doing it: this phone tries again in a few seconds.
        }
    }

    /// Saves a tournament only if it's still the way this phone read it.
    private func replace(_ ref: DocumentReference, before: String, after: String, in db: Firestore) async throws {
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
    }

    // MARK: Lost connections
    //
    // While a round is open, every player's phone writes `seenAt` every few seconds. When a
    // phone goes quiet, its opponents see "Waiting for opponent to reconnect" for one minute.
    // Not back by then: the player is added to the round's `forfeits` and the others go on.

    /// How often a phone says it's still here, and how long it can be quiet before it counts as gone.
    private static let beatEvery: TimeInterval = 8
    private static let quietLimit: TimeInterval = 20
    /// The time a player gets to come back.
    static let reconnectTime: TimeInterval = 60

    /// When this phone last noticed a sign of life from each player. Uses this phone's own clock,
    /// so phones with a wrong time can't throw anyone out.
    @ObservationIgnored private var lastHeard: [String: Date] = [:]
    @ObservationIgnored private var lastSeenAt: [String: Timestamp] = [:]
    @ObservationIgnored private var lastBeat = Date.distantPast
    /// Set while a sign of life from this phone hasn't reached the server yet.
    @ObservationIgnored private var unconfirmedBeat: Date?

    private func noteSeen(_ documents: [QueryDocumentSnapshot]) {
        for document in documents where document.documentID != currentUserID {
            let id = document.documentID
            if let seen = document.data()["seenAt"] as? Timestamp {
                if lastSeenAt[id] != seen {
                    lastSeenAt[id] = seen
                    lastHeard[id] = Date()
                }
            } else {        // an older version of the app: it can't be checked, so never thrown out
                lastSeenAt[id] = nil
                lastHeard[id] = nil
            }
        }
    }

    /// This phone hasn't reached the server for a while.
    func isOffline(at now: Date) -> Bool {
        unconfirmedBeat.map { now.timeIntervalSince($0) > 10 } ?? false
    }

    /// When a player who lost connection runs out of time; nil while they're connected.
    func reconnectDeadline(for playerID: String, in round: TournamentRound, of tournament: Tournament,
                           at now: Date) -> Date? {
        guard !round.isClosed, now >= round.startedAt, now < round.closesAt, !round.isForfeited(playerID),
              let group = round.group(of: playerID), !group.isBye, round.winnerByForfeit(of: group) == nil,
              !roundPlay(for: playerID, in: tournament.id, round: round.number).isFinished,
              let heard = lastHeard[playerID] else { return nil }
        let quietSince = max(heard, round.startedAt)
        guard now.timeIntervalSince(quietSince) >= Self.quietLimit else { return nil }
        return quietSince.addingTimeInterval(Self.quietLimit + Self.reconnectTime)
    }

    /// Players whose minute is over, in groups where someone else is still there to win.
    private func outOfTime(in t: Tournament, at now: Date) -> [String] {
        guard !t.isCancelled, !t.isComplete, let round = t.openRound else { return [] }
        return round.groups.flatMap { group -> [String] in
            let gone = group.playerIDs.filter { id in
                id != currentUserID && (reconnectDeadline(for: id, in: round, of: t, at: now).map { $0 <= now } ?? false)
            }
            let someoneThere = group.playerIDs.contains { id in
                guard !gone.contains(id), !round.isForfeited(id) else { return false }
                return id == currentUserID
                    || roundPlay(for: id, in: t.id, round: round.number).isFinished
                    || (lastHeard[id].map { now.timeIntervalSince($0) < Self.quietLimit } ?? false)
            }
            return someoneThere ? gone : []
        }
    }

    /// Run every second while the app is open: says "I'm here" during a round, and ends the
    /// match of an opponent who didn't come back.
    func checkConnections(isAdmin: Bool, now: Date = Date()) {
        guard db != nil else { return }
        sendBeat(now)
        for t in tournaments where isAdmin || canHelpRun(t) {
            guard !advancing.contains(t.id), now >= nextTry[t.id] ?? .distantPast,
                  !outOfTime(in: t, at: now).isEmpty else { continue }
            advancing.insert(t.id)
            nextTry[t.id] = now.addingTimeInterval(5)
            Task {
                await recordForfeits(t.id, isAdmin: isAdmin)
                advancing.remove(t.id)
            }
        }
    }

    private func sendBeat(_ now: Date) {
        guard let db, let me = currentUserID, me == Auth.auth().currentUser?.uid,
              unconfirmedBeat == nil, now.timeIntervalSince(lastBeat) >= Self.beatEvery,
              tournaments.contains(where: { t in
                  guard !t.isCancelled, let round = t.openRound else { return false }
                  return now >= round.startedAt && now < round.closesAt
                      && round.playerIDs.contains(me) && !round.isForfeited(me)
              }) else { return }
        lastBeat = now
        unconfirmedBeat = now
        db.collection("tournamentPlayers").document(me)
            .updateData(["seenAt": FieldValue.serverTimestamp()]) { [weak self] _ in
                MainActor.assumeIsolated { self?.unconfirmedBeat = nil }
            }
    }

    /// Checked again with the newest data from the server first, so a player who just came
    /// back (or whose silence was this phone's own bad connection) isn't thrown out.
    private func recordForfeits(_ id: UUID, isAdmin: Bool) async {
        guard let db else { return }
        let ref = db.collection("tournaments").document(id.uuidString)
        do {
            applyPlayers(try await db.collection("tournamentPlayers").getDocuments(source: .server).documents)
            guard let before = try await ref.getDocument(source: .server).data()?["json"] as? String,
                  var latest = Self.decode(Tournament.self, from: before),
                  isAdmin || canHelpRun(latest), let i = index(of: id) else { return }
            let gone = outOfTime(in: latest, at: Date())
            guard !gone.isEmpty, let r = latest.rounds.indices.last else { return }
            latest.rounds[r].forfeits = (latest.rounds[r].forfeits ?? []) + gone

            // Worked out on this phone's copy, then put back: the server decides.
            let shown = tournaments[i]
            tournaments[i] = latest
            if isDue(latest, now: Date(), lag: 0) { closeRound(latest, saving: false) }
            let after = Self.json(tournaments[i])
            tournaments[i] = shown
            guard let after else { return }
            try await replace(ref, before: before, after: after, in: db)
        } catch {
            // Offline: tried again in a few seconds.
        }
    }

    #if DEBUG
    /// Xcode previews only: you plus 7 made-up players, round 1 played (you won your duel),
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
        for name in ["Nova", "Atlas", "Pixel", "Echo", "Juniper", "Orbit", "Maple"] {
            var entry = PlayerEntry(name: name)
            entry.joinedIDs = [t.id]
            store.players["preview-\(name)"] = entry
        }
        try? store.join(t)
        try? store.startTournament(t)
        guard let started = store.tournament(t.id), let round = started.openRound else { return store }
        for id in round.playerIDs {
            // You get all 3 right to win, or 1 to lose; everyone else gets 2.
            let right = id == store.currentUserID ? (youWin ? 3 : 1) : 2
            var play = RoundPlay()
            for (n, question) in started.questions(in: round).enumerated() {
                play.startedAt[question.id] = round.startedAt
                play.responses[question.id] = QuestionResponse(choice: n < right ? 0 : 1,
                                                               answeredAt: round.startedAt.addingTimeInterval(4))
            }
            play.currentIndex = round.questionIDs.count
            play.isFinished = true
            store.players[id]?.rounds[key(t.id, round.number)] = play
        }
        store.closeRound(started)
        return store
    }

    /// Previews: the semi-final is under way and your opponent lost connection 35 seconds ago.
    static func previewDisconnect(outOfTime: Bool = false) -> TournamentStore {
        let store = previewBracket()
        guard let i = store.tournaments.indices.first, let r = store.tournaments[i].rounds.indices.last,
              let rival = store.tournaments[i].rounds[r].group(of: "preview-me")?.playerIDs.first(where: { $0 != "preview-me" })
        else { return store }
        store.tournaments[i].rounds[r].startedAt = Date().addingTimeInterval(-40)
        store.lastHeard[rival] = Date().addingTimeInterval(-35)
        if outOfTime { store.tournaments[i].rounds[r].forfeits = [rival] }
        return store
    }
    #endif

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

    /// Real results: everyone in the draw, placed 1st, 2nd, 3rd…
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
        guard let db, let tournament = tournament(tournamentID), let json = Self.json(tournament) else { return }
        db.collection("tournaments").document(tournamentID.uuidString)
            .setData(["json": json, "updatedAt": FieldValue.serverTimestamp(),
                      // Read by the rules: from this moment players' phones may move it on.
                      "startsAt": Timestamp(date: tournament.startsAt)]) { [weak self] error in
                MainActor.assumeIsolated { self?.report(error) }
            }
    }

    /// Saves the signed-in player's joins and answers online and the phone copy.
    private func saveMe() {
        saveLocal()
        guard let db, let id = currentUserID, id == Auth.auth().currentUser?.uid,
              let entry = players[id], let json = Self.json(entry) else { return }
        db.collection("tournamentPlayers").document(id)
            .setData(["json": json, "updatedAt": FieldValue.serverTimestamp(),
                      "seenAt": FieldValue.serverTimestamp()]) { [weak self] error in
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
                let before = Dictionary(self.tournaments.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
                let joined = self.joinedIDs
                TournamentNotifier.announceChanges(old: before, new: remote,
                                                   isJoined: { joined.contains($0.id) },
                                                   me: self.currentUserID)
                let remoteIDs = Set(remote.map(\.id))
                // Keep tournaments created on this phone that are still on their way up.
                self.tournaments = remote + self.tournaments.filter {
                    !remoteIDs.contains($0.id) && self.pendingUpload.contains($0.id)
                }
                self.refreshAllCounts()
                self.syncError = nil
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

    /// What `applyPlayers` last took in, so a sign of life alone doesn't redraw every screen.
    @ObservationIgnored private var appliedJSON: [String: String]?

    /// Takes in every player's joins and answers.
    private func applyPlayers(_ documents: [QueryDocumentSnapshot]) {
        noteSeen(documents)
        let json = Dictionary(documents.map { ($0.documentID, $0.data()["json"] as? String ?? "") },
                              uniquingKeysWith: { first, _ in first })
        guard json != appliedJSON else { return }
        appliedJSON = json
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
