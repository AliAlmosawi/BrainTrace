//
//  RoundResultCards.swift
//  BrainTrace
//
//  What a player sees after a round: waiting for their group (with every other
//  group live), winning their group, or being knocked out (and by how much).
//

import SwiftUI

/// Your score next to the group winner's (or runner-up's).
struct RoundMargin {
    let you: RoundScore
    let other: RoundScore
    let otherID: String?
    var difference: Int { abs(you.points - other.points) }

    init(store: TournamentStore, tournament: Tournament, round: TournamentRound, group: MatchGroup) {
        let me = store.currentUserID ?? ""
        let ranking = store.ranking(of: group, in: round, of: tournament)
        // Won: compare with the runner-up. Lost: compare with the winner.
        let otherID = ranking.first == me ? ranking.dropFirst().first : ranking.first
        self.you = store.score(of: me, in: round, of: tournament)
        self.otherID = otherID
        self.other = otherID.map { store.score(of: $0, in: round, of: tournament) } ?? RoundScore()
    }

    /// Why the winner won when the points were level.
    var tieBreakText: String {
        if you.correct != other.correct { return "Same points, decided on correct answers." }
        return "Same points, decided on speed."
    }
}

// MARK: - Waiting for your group

struct WaitingForGroupCard: View {
    let tournament: Tournament
    let round: TournamentRound
    let group: MatchGroup
    let now: Date

    @Environment(TournamentStore.self) private var store

    var body: some View {
        let me = store.currentUserID ?? ""
        let mine = store.score(of: me, in: round, of: tournament)
        let stillPlaying = group.playerIDs.filter {
            $0 != me && !round.isForfeited($0) && !store.score(of: $0, in: round, of: tournament).isFinished
        }

        VStack(alignment: .leading, spacing: 10) {
            BadgePill(text: "ROUND DONE", style: .mint)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(mine.points)")
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                    .contentTransition(.numericText())
                Text("points")
                    .btFont(size: 16, weight: .semibold)
                    .foregroundColor(.white.opacity(0.8))
            }
            Text("\(mine.correct) of \(round.questionIDs.count) right · the top score in your group moves up, the rest are eliminated")
                .btFont(size: 13)
                .foregroundColor(.white.opacity(0.85))
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                Text(stillPlaying.isEmpty
                     ? "Everyone's done. Results in a moment…"
                     : "Waiting for \(stillPlaying.count) more in your group · closes in \(clockText(max(0, Int(round.closesAt.timeIntervalSince(now)))))")
                    .btFont(size: 12, weight: .medium)
                    .foregroundColor(.white)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .btHeroCard(radius: 24, padding: 20)
    }
}

/// Every other group in this round, live.
struct OtherGroupsSection: View {
    let tournament: Tournament
    let round: TournamentRound

    @Environment(TournamentStore.self) private var store

    var body: some View {
        let me = store.currentUserID ?? ""
        let others = round.groups.enumerated().filter { !$0.element.playerIDs.contains(me) }

        if !others.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Other groups")
                        .btFont(size: 17, weight: .semibold)
                        .foregroundColor(.btInk)
                    Spacer()
                    let done = round.groups.filter { g in
                        g.isBye || round.winnerByForfeit(of: g) != nil
                            || g.playerIDs.allSatisfy { round.isForfeited($0) || store.score(of: $0, in: round, of: tournament).isFinished }
                    }.count
                    Text("\(done) of \(round.groups.count) groups done")
                        .btFont(size: 11, weight: .medium)
                        .foregroundColor(.btMuted)
                }
                ForEach(others, id: \.element.id) { index, group in
                    GroupCard(tournament: tournament, round: round, group: group,
                              title: "Group \(index + 1)\(round.isClosed ? "" : " · live")")
                }
            }
        }
    }
}

// MARK: - You won your group

struct GroupWinCard: View {
    let tournament: Tournament
    let round: TournamentRound
    let group: MatchGroup
    var nextText: String? = nil

    @Environment(TournamentStore.self) private var store
    @State private var appeared = false

    var body: some View {
        let margin = RoundMargin(store: store, tournament: tournament, round: round, group: group)

        VStack(spacing: 12) {
            Image(systemName: round.isFinal ? "trophy.fill" : "star.circle.fill")
                .font(.system(size: 54))
                .foregroundStyle(Color.btWarm)
                .scaleEffect(appeared ? 1 : 0.4)
                .rotationEffect(.degrees(appeared ? 0 : -25))

            Text(round.isFinal ? "You won the final!" : "You won your group!")
                .btFont(size: 26, weight: .bold)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)

            Text(tournament.roundName(round).uppercased())
                .btFont(size: 11, weight: .bold)
                .foregroundColor(.btMintFill)

            if group.isBye {
                Text("You had a bye this round and go straight through.")
                    .btFont(size: 14)
                    .foregroundColor(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
            } else if let rival = margin.otherID {
                ScoreVersus(leftName: "You", left: margin.you,
                            rightName: store.name(of: rival), right: margin.other,
                            leftWins: true)
                Text(round.isForfeited(rival) ? "\(store.name(of: rival)) didn't reconnect in time, so you win"
                     : margin.difference > 0
                     ? "You beat \(store.name(of: rival)) by \(margin.difference) points"
                     : "You beat \(store.name(of: rival)). \(margin.tieBreakText)")
                    .btFont(size: 14, weight: .semibold)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
            }

            if let nextText {
                Text(nextText)
                    .btFont(size: 12)
                    .foregroundColor(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .btHeroCard(radius: 26, padding: 22)
        .confetti(trigger: appeared)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { appeared = true }
            GameEffects.celebrate()
        }
    }
}

// MARK: - Knocked out

struct KnockoutCard: View {
    let tournament: Tournament
    let round: TournamentRound
    let group: MatchGroup
    let place: Int

    @Environment(TournamentStore.self) private var store

    /// Knockout place: everyone out in the same round shares it.
    private var placeLine: String {
        let you = store.standings(for: tournament).first(where: \.isYou)
        let winner = group.winnerID.map { store.name(of: $0) } ?? "The winner"
        let shared = you.map { "You share \($0.placeText) of \(tournament.bracketPlayerIDs.count)." } ?? ""
        return "\(winner) moves up the bracket. \(shared)"
    }

    var body: some View {
        let margin = RoundMargin(store: store, tournament: tournament, round: round, group: group)
        let winnerName = margin.otherID.map { store.name(of: $0) } ?? "The winner"
        let lostConnection = round.isForfeited(store.currentUserID ?? "")

        VStack(spacing: 14) {
            Image(systemName: lostConnection ? "wifi.slash" : "flag.slash.fill")
                .font(.system(size: 40))
                .foregroundStyle(Color.btDanger)

            Text("Eliminated")
                .btFont(size: 26, weight: .bold)
                .foregroundColor(.btInk)
            Text("in \(tournament.roundName(round).lowercased())")
                .btFont(size: 13)
                .foregroundColor(.btMuted)

            VStack(spacing: 2) {
                if !lostConnection {
                    Text(margin.difference > 0 ? "−\(margin.difference)" : "Tie")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.btDanger)
                }
                Text(lostConnection ? "You were disconnected for over a minute, so \(winnerName) went through"
                     : margin.difference > 0
                     ? "You lost to \(winnerName) by \(margin.difference) points"
                     : "You lost to \(winnerName). \(margin.tieBreakText)")
                    .btFont(size: 14, weight: .semibold)
                    .foregroundColor(.btInk)
                    .multilineTextAlignment(.center)
            }

            ScoreVersus(leftName: "You", left: margin.you, rightName: winnerName, right: margin.other,
                        leftWins: false, onDark: false)

            if !lostConnection && margin.difference > 0 && margin.difference <= 50 {
                Text("So close! One faster answer could have turned it around.")
                    .btFont(size: 12)
                    .foregroundColor(.btTealText)
                    .multilineTextAlignment(.center)
            }

            Text(placeLine)
                .btFont(size: 12)
                .foregroundColor(.btMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.btSurface)
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.btDanger.opacity(0.25), lineWidth: 1))
                .shadow(color: .btShadow, radius: 10, y: 4)
        )
        .onAppear { GameEffects.answer(correct: false) }
    }
}

// MARK: - Score bars

/// Two players' round points as bars, with right answers underneath.
struct ScoreVersus: View {
    let leftName: String
    let left: RoundScore
    let rightName: String
    let right: RoundScore
    let leftWins: Bool
    var onDark = true

    var body: some View {
        let top = Double(max(left.points, right.points, 1))
        VStack(spacing: 10) {
            bar(leftName, left, fraction: Double(left.points) / top, highlight: leftWins)
            bar(rightName, right, fraction: Double(right.points) / top, highlight: !leftWins)
        }
    }

    private func bar(_ name: String, _ score: RoundScore, fraction: Double, highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name)
                    .btFont(size: 13, weight: .semibold)
                    .lineLimit(1)
                Spacer()
                Text("\(score.points) pts · \(score.correct) right")
                    .btFont(size: 12, weight: .medium)
                    .monospacedDigit()
            }
            .foregroundColor(onDark ? .white : .btInk)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(onDark ? Color.white.opacity(0.18) : Color.btMuted.opacity(0.15))
                    Capsule()
                        .fill(highlight ? Color.btWarm : (onDark ? Color.white.opacity(0.55) : Color.btDanger.opacity(0.6)))
                        .frame(width: max(8, geo.size.width * fraction))
                }
            }
            .frame(height: 10)
        }
    }
}

#Preview("Won / knocked out") {
    let win = TournamentStore.previewBracket(youWin: true)
    let lose = TournamentStore.previewBracket(youWin: false)
    ScrollView {
        VStack(spacing: 20) {
            if let t = win.tournaments.first, let r = t.rounds.first, let g = r.group(of: "preview-me") {
                GroupWinCard(tournament: t, round: r, group: g, nextText: "Next up: semi-final in 0:15")
                    .environment(win)
            }
            if let t = lose.tournaments.first, let r = t.rounds.first, let g = r.group(of: "preview-me") {
                KnockoutCard(tournament: t, round: r, group: g, place: 6)
                    .environment(lose)
            }
        }
        .padding(20)
    }
    .background(AppBackground())
    .previewEnvironment()
}

// MARK: - Champion

struct ChampionHero: View {
    let tournament: Tournament

    @State private var appeared = false

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 70))
                .foregroundStyle(Color.btWarm)
                .shadow(color: .btWarm.opacity(0.6), radius: appeared ? 18 : 0)
                .scaleEffect(appeared ? 1 : 0.3)
            Text("CHAMPION")
                .btFont(size: 12, weight: .bold)
                .tracking(2)
                .foregroundColor(.btMintFill)
            Text("You won \(tournament.title)!")
                .btFont(size: 24, weight: .bold)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Text("Won \(tournament.rounds.count) match\(tournament.rounds.count == 1 ? "" : "es") in a row · last one standing of \(tournament.bracketPlayerIDs.count)")
                .btFont(size: 13)
                .foregroundColor(.white.opacity(0.85))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .btHeroCard(radius: 26, padding: 24)
        .onAppear { withAnimation(.spring(response: 0.6, dampingFraction: 0.5)) { appeared = true } }
    }
}
