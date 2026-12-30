//
//  TournamentPlayersView.swift
//  BrainTrace
//
//  Admin: everyone in a tournament. Before the draw you can remove (and put back)
//  players; once it starts you see who's still in, who was knocked out, and their place.
//

import SwiftUI

struct TournamentPlayersView: View {
    let tournamentID: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var search = ""
    @State private var toRemove: String?
    @State private var errorMessage: String?

    private var tournament: Tournament? { store.tournament(tournamentID) }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: { dismiss() })

                if let t = tournament {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Players")
                                    .btFont(size: 30, weight: .semibold)
                                    .foregroundColor(.btInk)
                                Text(t.title)
                                    .font(.subheadline)
                                    .foregroundColor(.btMuted)
                            }
                            .padding(.top, 8)

                            summary(t)

                            TextField("Search players", text: $search)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.btSurface))

                            if t.hasStarted {
                                bracketPlayers(t)
                            } else {
                                joinedPlayers(t)
                            }
                        }
                        .btReadableWidth()
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .hostsTournaments()
        .alert("Remove this player?", isPresented: Binding(get: { toRemove != nil }, set: { if !$0 { toRemove = nil } })) {
            Button("Remove", role: .destructive) {
                if let id = toRemove, let t = tournament {
                    do { try store.removePlayer(id, from: t) } catch { errorMessage = error.localizedDescription }
                }
            }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("\(toRemove.map { store.name(of: $0) } ?? "They") won't be drawn into a group. You can put them back before the start.")
        }
        .alert("Something went wrong", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func matches(_ id: String) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || store.name(of: id).localizedCaseInsensitiveContains(query)
    }

    private func summary(_ t: Tournament) -> some View {
        let standings = store.standings(for: t)
        let total = t.hasStarted ? t.bracketPlayerIDs.count : store.joinedPlayerIDs(in: t).count
        let stillIn = standings.filter(\.isStillIn).count

        return HStack(spacing: 12) {
            stat("\(total)", t.hasStarted ? "In the draw" : "Joined")
            if t.hasStarted {
                stat(t.isComplete ? "—" : "\(stillIn)", "Still in")
                stat("\(total - (t.isComplete ? 0 : stillIn))", t.isComplete ? "Placed" : "Knocked out")
            } else {
                stat("\(max(0, t.capacity - total))", "Places left")
                stat("\(store.removedPlayers(in: t).count)", "Removed")
            }
        }
    }

    private func stat(_ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .btFont(size: 22, weight: .semibold)
                .foregroundColor(.btInk)
            Text(caption)
                .btFont(size: 11)
                .foregroundColor(.btMuted)
        }
        .btCard()
    }

    // MARK: Before the draw

    @ViewBuilder
    private func joinedPlayers(_ t: Tournament) -> some View {
        let joined = store.joinedPlayerIDs(in: t).filter(matches)
        let removed = store.removedPlayers(in: t).filter(matches)

        VStack(alignment: .leading, spacing: 12) {
            Text("Joined · \(joined.count)")
                .btFont(size: 16, weight: .medium)
                .foregroundColor(.btInk)
            if joined.isEmpty {
                Text(search.isEmpty ? "No one has joined yet. Share the invite code \(t.inviteCode)." : "No matches.")
                    .btFont(size: 13)
                    .foregroundColor(.btMuted)
            }
            ForEach(joined, id: \.self) { id in
                HStack(spacing: 12) {
                    InitialsAvatar(name: store.name(of: id))
                    Text(store.name(of: id))
                        .btFont(size: 14, weight: .semibold)
                        .foregroundColor(.btInk)
                    Spacer()
                    Button("Remove") { toRemove = id }
                        .btFont(size: 13, weight: .medium)
                        .foregroundColor(.btDanger)
                }
            }
        }
        .btCard()

        if !removed.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Removed · \(removed.count)")
                    .btFont(size: 16, weight: .medium)
                    .foregroundColor(.btInk)
                ForEach(removed, id: \.self) { id in
                    HStack(spacing: 12) {
                        InitialsAvatar(name: store.name(of: id))
                        Text(store.name(of: id))
                            .btFont(size: 14)
                            .foregroundColor(.btMuted)
                        Spacer()
                        Button("Put back") { store.restorePlayer(id, to: t) }
                            .btFont(size: 13, weight: .medium)
                            .foregroundColor(.btTealText)
                    }
                }
            }
            .btCard()
        }
    }

    // MARK: During and after

    private func bracketPlayers(_ t: Tournament) -> some View {
        let standings = store.standings(for: t).filter { matches($0.playerID) }

        return VStack(alignment: .leading, spacing: 12) {
            Text(t.isComplete ? "Final places" : "Current places")
                .btFont(size: 16, weight: .medium)
                .foregroundColor(.btInk)
            ForEach(standings) { s in
                HStack(spacing: 12) {
                    Text(ordinal(s.rank))
                        .btFont(size: 12, weight: .semibold)
                        .foregroundColor(s.rank <= 3 ? .btWarmText : .btMuted)
                        .frame(width: 36, alignment: .leading)
                    InitialsAvatar(name: s.name)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.name)
                            .btFont(size: 14, weight: .semibold)
                            .foregroundColor(.btInk)
                        Text("\(s.correct)/\(s.answered) correct across \(s.roundReached) round\(s.roundReached == 1 ? "" : "s")")
                            .btFont(size: 11)
                            .foregroundColor(.btMuted)
                    }
                    Spacer()
                    BadgePill(text: t.isComplete ? (s.rank == 1 ? "CHAMPION" : "FINISHED")
                              : s.isStillIn ? "STILL IN" : "OUT · R\(s.roundReached)",
                              style: s.isStillIn || s.rank == 1 ? .mint : .lavender)
                }
            }
        }
        .btCard()
    }
}
