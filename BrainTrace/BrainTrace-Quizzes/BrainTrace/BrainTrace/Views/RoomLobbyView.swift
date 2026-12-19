//
//  RoomLobbyView.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

import SwiftUI

struct RoomLobbyView: View {
    @Binding var path: [PlayRoute]
    @EnvironmentObject private var quiz: QuizStore

    @State private var showLeave = false

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                RoomHeader(onBack: { showLeave = true },
                           trailingTitle: "Leave",
                           trailingAction: { showLeave = true })

                if let room = quiz.room {
                    content(room)
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .confirmationDialog("Leave this room?", isPresented: $showLeave, titleVisibility: .visible) {
            Button("Leave room", role: .destructive) {
                quiz.leaveRoom()
                path.removeAll()
            }
            Button("Stay", role: .cancel) {}
        } message: {
            Text("Other players will notice you've gone.")
        }
    }

    private func content(_ room: QuizRoom) -> some View {
        let me = room.players.first { $0.isYou }
        let isReady = me?.isReady ?? false
        let isHost = quiz.isHost

        return VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your thinking circle")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(.btInk)
                        Text(room.usesCustomQuestions
                             ? "\(room.displayTopic) · \(room.questions.count) questions · Written by the host"
                             : "\(room.subject.rawValue) · \(room.questions.count) questions · Levels \(room.lowestLevel)–\(room.ceiling)")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                    .padding(.top, 8)

                    inviteCard(room)

                    HStack {
                        Text("Players · \(room.players.count) of \(room.capacity)")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.btInk)
                        Spacer()
                        Text("Min. 2 players")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.btTealText)
                    }

                    VStack(spacing: 14) {
                        ForEach(room.players) { player in
                            playerRow(player)
                        }

                        if room.openSeats > 0 {
                            HStack(spacing: 12) {
                                Image(systemName: "person.badge.plus")
                                    .foregroundColor(.btTealText)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(Color.btMintFill))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(room.openSeats == 1 ? "1 seat open" : "\(room.openSeats) seats open")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.btInk)
                                    Text("Waiting for a friend...")
                                        .font(.system(size: 11))
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                            }
                        }
                    }
                    .btCard()

                    // DEMO: remove with QuizSimulation.swift
                    if isHost && room.openSeats > 0 {
                        Button("DEMO · Invite a simulated friend") {
                            QuizSimulation.addFriend(to: room.code, in: quiz)
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.btPurpleText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.btLavenderFill.opacity(0.7)))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }

            VStack(spacing: 10) {
                if isHost {
                    Button("Start match · \(room.players.count) players") {
                        quiz.startMatchAsHost()
                    }
                    .buttonStyle(BTButtonStyle())
                    .disabled(!room.canStart)
                    .opacity(room.canStart ? 1 : 0.5)

                    Text(room.canStart ? "Everyone is ready. You're good to go."
                                       : "Waiting for at least 2 players, all ready.")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                } else {
                    Button(isReady ? "✓ You're ready" : "I'm ready") {
                        quiz.setReady(!isReady)
                    }
                    .buttonStyle(BTButtonStyle())

                    Text("Waiting for the host to start the match.")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    private func inviteCard(_ room: QuizRoom) -> some View {
        let message = "Join my BrainTrace quiz room! Open Play, choose Join room and enter the code \(room.code)."

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("INVITE CODE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.btTealText)
                    Text(room.code)
                        .font(.system(size: 34, weight: .semibold, design: .monospaced))
                        .kerning(3)
                        .foregroundColor(.btInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Spacer()
                ShareLink(item: message) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundColor(.btTealText)
                }
            }

            ShareLink(item: message) {
                Text("Share invite")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.btTealText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.7)))
            }
        }
        .btCard(fill: .btMintFill)
    }

    private func playerRow(_ player: RoomPlayer) -> some View {
        let status: String
        if player.isHost {
            status = player.isReady ? "Host · Ready" : "Host"
        } else {
            status = player.isReady ? "Ready" : "Not ready"
        }

        return HStack(spacing: 12) {
            QuizAvatar(name: player.name)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.btInk)
                Text(status)
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }
            Spacer()
            if player.isReady {
                Image(systemName: "checkmark.circle")
                    .foregroundColor(.btTealText)
            }
        }
    }
}
