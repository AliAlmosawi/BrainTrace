//
//  BracketView.swift
//  BrainTrace
//
//  Every round of a knockout tournament: the random groups, live scores and who
//  went through. Shared by players and admins.
//

import SwiftUI

struct BracketView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum Mode: String, CaseIterable { case branches = "Branches", rounds = "Rounds" }
    @State private var mode: Mode = .branches

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: { dismiss() })

                if let t = store.tournament(tournamentID) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bracket")
                            .btFont(size: 30, weight: .semibold)
                            .foregroundColor(.btInk)
                        Text("\(t.title) · \(t.formatLine)")
                            .font(.subheadline)
                            .foregroundColor(.btMuted)
                        Picker("View", selection: $mode) {
                            ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .padding(.top, 4)
                    }
                    .btReadableWidth()
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }

                if let t = store.tournament(tournamentID), mode == .branches {
                    // Redraws every second so live scores move.
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        BracketTreeView(tournament: t)
                    }
                } else if let t = store.tournament(tournamentID) {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        ScrollView(showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 16) {
                                if t.rounds.isEmpty {
                                    Text("Groups are drawn at random when the tournament starts. \(store.joinedPlayerIDs(in: t).count) joined so far.")
                                        .btFont(size: 13)
                                        .foregroundColor(.btMuted)
                                        .btCard()
                                }

                                ForEach(t.rounds.reversed()) { round in
                                    RoundSection(tournament: t, round: round, now: context.date)
                                }
                            }
                            .btReadableWidth()
                            .padding(.horizontal, 20)
                            .padding(.top, 12)
                            .padding(.bottom, 24)
                        }
                    }
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .hostsTournaments()
    }
}

/// One round: its status and every group in it.
struct RoundSection: View {
    let tournament: Tournament
    let round: TournamentRound
    let now: Date

    @Environment(TournamentStore.self) private var store

    private var statusText: String {
        if round.isClosed { return "Finished" }
        if now < round.startedAt { return "Starts in \(clockText(Int(round.startedAt.timeIntervalSince(now).rounded(.up))))" }
        return "Live · closes in \(clockText(max(0, Int(round.closesAt.timeIntervalSince(now)))))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tournament.roundName(round))
                    .btFont(size: 18, weight: .semibold)
                    .foregroundColor(.btInk)
                Spacer()
                BadgePill(text: statusText.uppercased(), style: round.isClosed ? .lavender : .mint)
            }
            Text("\(round.playerIDs.count.counted("player")) · \(round.groups.count) group\(round.groups.count == 1 ? "" : "s") · \(round.questionIDs.count.counted("question"))")
                .btFont(size: 12)
                .foregroundColor(.btMuted)

            ForEach(Array(round.groups.enumerated()), id: \.element.id) { index, group in
                GroupCard(tournament: tournament, round: round, group: group,
                          title: round.isFinal ? "Final group" : "Group \(index + 1)")
            }
        }
    }
}

/// A group's players, best first, with their score in this round.
struct GroupCard: View {
    let tournament: Tournament
    let round: TournamentRound
    let group: MatchGroup
    let title: String

    @Environment(TournamentStore.self) private var store

    var body: some View {
        let ranking = store.ranking(of: group, in: round, of: tournament)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title.uppercased())
                    .btFont(size: 10, weight: .bold)
                    .foregroundColor(.btTealText)
                Spacer()
                if group.isBye {
                    Text("BYE · GOES THROUGH")
                        .btFont(size: 10, weight: .bold)
                        .foregroundColor(.btMuted)
                }
            }

            ForEach(Array(ranking.enumerated()), id: \.element) { position, playerID in
                let score = store.score(of: playerID, in: round, of: tournament)
                let isWinner = round.isClosed && group.winnerID == playerID
                let isYou = playerID == store.currentUserID

                HStack(spacing: 10) {
                    Text(round.isFinal && round.isClosed ? ordinal(position + 1) : "\(position + 1)")
                        .btFont(size: 12, weight: .semibold)
                        .foregroundColor(.btMuted)
                        .frame(width: 30, alignment: .leading)
                    Text(store.name(of: playerID))
                        .btFont(size: 14, weight: isYou ? .bold : .regular)
                        .foregroundColor(.btInk)
                    if isWinner {
                        Image(systemName: round.isFinal ? "trophy.fill" : "arrow.up.right.circle.fill")
                            .foregroundColor(round.isFinal ? .btWarm : .btButtonGreen)
                            .accessibilityLabel(round.isFinal ? "Champion" : "Goes through")
                    }
                    Spacer()
                    Text("\(score.points) pts")
                        .btFont(size: 13, weight: .semibold)
                        .monospacedDigit()
                        .foregroundColor(.btInk)
                    Text(round.isForfeited(playerID) ? "Disconnected"
                         : round.isClosed || score.isFinished ? "\(score.correct)/\(round.questionIDs.count) right"
                         : "\(score.answered)/\(round.questionIDs.count) played")
                        .btFont(size: 11)
                        .monospacedDigit()
                        .foregroundColor(.btMuted)
                        .frame(minWidth: 54, alignment: .trailing)
                }
                .padding(.vertical, 2)
                .opacity(round.isClosed && !isWinner && !round.isFinal ? 0.55 : 1)
            }
        }
        .btCard(fill: group.playerIDs.contains(store.currentUserID ?? "") ? .btMintFill : .btSurface)
    }
}

// MARK: - Host autopilot

extension View {
    /// Starts tournaments at their time and moves rounds on: an admin's phone first, or a
    /// joined player's phone if no admin has the app open
    /// (closes a round when its time is up or everyone in it has finished, then draws the next).
    func hostsTournaments() -> some View { modifier(HostAutopilot()) }
}

private struct HostAutopilot: ViewModifier {
    @Environment(TournamentStore.self) private var store
    @Environment(AuthService.self) private var auth

    func body(content: Content) -> some View {
        let hosts = auth.isAdmin
        content.task(id: hosts) {
            while !Task.isCancelled {
                // No admin's app open? Then the players' phones keep the tournament going.
                if hosts { store.autoAdvanceAll() } else { store.autoAdvanceAsPlayer() }
                store.checkConnections(isAdmin: hosts)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

// MARK: - Match history

enum TournamentHistory {
    /// Once your run is over (knocked out, or the tournament finished), the tournament goes
    /// into your match history once, so it counts towards level, streak, mastery and badges.
    static func recordIfFinished(_ tournament: Tournament, store: TournamentStore, player: PlayerStore) {
        guard !tournament.isCancelled else { return }
        switch store.status(in: tournament) {
        case .eliminated, .finished: break
        default: return
        }
        guard let you = store.standings(for: tournament).first(where: \.isYou) else { return }
        let won = tournament.championID != nil && tournament.championID == store.currentUserID
        // You can win without answering, when your opponents lost connection.
        guard you.answered > 0 || won else { return }
        let place = medalPlace(of: you, in: tournament)
        // The day you played, not the day this was saved, so streaks stay right.
        let playedAt = tournament.rounds.last { $0.playerIDs.contains(you.playerID) }?.closesAt ?? Date()

        // Every question you were given counts, also the ones you never opened.
        let given = tournament.rounds
            .filter { round in round.groups.contains { !$0.isBye && $0.playerIDs.contains(you.playerID) } }
            .map(\.questionIDs.count).reduce(0, +)

        if player.matches.contains(where: { $0.id == tournament.id }) {
            player.settleTournament(id: tournament.id, won: won, place: place, title: tournament.title)
            return
        }
        player.record(MatchRecord(id: tournament.id,
                                  date: min(playedAt, Date()),
                                  subject: tournament.quizSubject,
                                  mode: .tournament,
                                  difficultyLevel: tournament.difficultyLevel,
                                  questionsCorrect: you.correct,
                                  questionsTotal: max(you.answered, given),
                                  won: won,
                                  // "Others" topics aren't one of the four subjects, so they only
                                  // count towards the streak and the tournament's badge.
                                  unranked: tournament.isCustomSubject || you.answered == 0 ? true : nil,
                                  customSubject: tournament.isCustomSubject ? tournament.subject : nil,
                                  tournamentPlace: place,
                                  tournamentTitle: place == nil ? nil : tournament.title))
    }

    /// 1, 2 or 3 once the final has been played, otherwise nil. When exactly two players share
    /// "3rd–4th" (both semi-final losers), both get 3rd place.
    static func medalPlace(of you: Standing, in tournament: Tournament) -> Int? {
        guard tournament.championID != nil else { return nil }
        if you.rank == 1 { return 1 }
        guard you.answered > 0 else { return nil }
        if you.rank <= 3 { return you.rank }
        return you.placeText == "3rd–4th" ? 3 : nil
    }
}
