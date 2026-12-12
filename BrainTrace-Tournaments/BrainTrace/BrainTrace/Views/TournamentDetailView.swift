//
//  TournamentDetailView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

import SwiftUI


struct TournamentDetailView: View {
    let id: UUID

    @EnvironmentObject private var store: TournamentStore
    @EnvironmentObject private var session: DemoSession
    @Environment(\.dismiss) private var dismiss

    @State private var showLeaveConfirm = false
    @State private var showCancelConfirm = false
    @State private var errorMessage: String?

    private var tournament: Tournament? {
        store.tournaments.first { $0.id == id }
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                BrandHeader(onBack: { dismiss() })    // arrow shown: this screen was pushed

                if let t = tournament {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(t.title)
                                    .font(.system(size: 30, weight: .semibold))
                                    .foregroundColor(.btInk)
                                Text(t.scheduleLine)
                                    .font(.subheadline)
                                    .foregroundColor(.gray)
                            }
                            .padding(.top, 8)

                            if session.isAdmin {
                                adminContent(t)
                            } else {
                                playerContent(t)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                        .padding(.bottom, 24)
                    }
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Leave the tournament?", isPresented: $showLeaveConfirm, titleVisibility: .visible) {
            Button("Leave tournament", role: .destructive) {
                if let t = tournament { store.leave(t) }
            }
            Button("Stay in tournament", role: .cancel) {}
        } message: {
            Text("You'll give up your place. You can rejoin while places are open.")
        }
        .confirmationDialog("Cancel this tournament?", isPresented: $showCancelConfirm, titleVisibility: .visible) {
            Button("Confirm cancellation", role: .destructive) {
                if let t = tournament { store.cancel(t) }
            }
            Button("Keep tournament", role: .cancel) {}
        } message: {
            Text("This is a demo. Learners will see the tournament as cancelled.")
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.btTealText)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "brain.head.profile")
                    .foregroundColor(.btTealText)
                Text("Brain Trace")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btInk)
            }

            Spacer()

            Color.clear.frame(width: 18, height: 18)   // keeps the title centered
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: Player view

    @ViewBuilder
    private func playerContent(_ t: Tournament) -> some View {
        let joined = store.isJoined(t)

        card(fill: Color.btMintFill) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: joined ? "checkmark.circle" : "person.2")
                    .font(.system(size: 22))
                    .foregroundColor(.btTealText)
                VStack(alignment: .leading, spacing: 4) {
                    Text(statusTitle(t, joined: joined))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.btInk)
                    Text("\(t.participantCount) of \(t.capacity) places filled · Entry is free")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
            }
        }

        Text(t.featuredSummary)
            .font(.system(size: 14))
            .foregroundColor(.gray)
            .fixedSize(horizontal: false, vertical: true)

        card {
            VStack(alignment: .leading, spacing: 14) {
                detailRow("checklist", "\(t.questionCount) questions · ~\(t.durationMinutes) minutes", t.subject)
                detailRow("slider.horizontal.3", "Levels \(t.minLevel)–\(t.maxLevel)", "Your ceiling stays in place.")
                detailRow("scalemass", "Fair final standings", "Equal scores share a place.")
            }
        }

        if t.status == .published {
            if joined {
                disabledBar(t.lobbyOpensText)
                Button("Leave tournament") { showLeaveConfirm = true }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.btTealText)
                    .frame(maxWidth: .infinity)
            } else if t.isFull {
                disabledBar("Tournament full")
            } else {
                Button("Join tournament") {
                    do { try store.join(t) } catch { errorMessage = error.localizedDescription }
                }
                .buttonStyle(BTButtonStyle())
            }
        }
    }

    private func statusTitle(_ t: Tournament, joined: Bool) -> String {
        switch t.status {
        case .cancelled: "This tournament was cancelled"
        case .completed: "This tournament has finished"
        default:
            if joined { "You're on the list" }
            else if t.isFull { "This tournament is full" }
            else { "Places are open" }
        }
    }

    // MARK: Admin view

    @ViewBuilder
    private func adminContent(_ t: Tournament) -> some View {
        card(fill: Color.btDeepGreen) {
            VStack(alignment: .leading, spacing: 8) {
                Text(t.participantCount == 0 ? "Ready for the first learner" : "\(t.participantCount) learners so far")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                Group {
                    Text("\(t.participantCount) / \(t.capacity) places filled")
                    Text(t.scheduleLine)
                    Text("\(t.subject) · Levels \(t.minLevel)–\(t.maxLevel) · \(t.questionCount) questions")
                }
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.75))
            }
        }

        card(fill: Color.btMintFill) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Invite code · \(t.inviteCode)")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.btInk)
                Text("Share this demo code with your learning circle.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
        }

        switch t.status {
        case .cancelled:
            Text("This tournament has been cancelled.")
                .font(.system(size: 14))
                .foregroundColor(.gray)
        case .completed:
            Text("This tournament has finished.")
                .font(.system(size: 14))
                .foregroundColor(.gray)
        default:
            Button("Cancel tournament") { showCancelConfirm = true }
                .buttonStyle(BTButtonStyle(kind: .secondary))
        }
    }

    // MARK: Helpers

    private func card<Content: View>(fill: Color = .white, @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20).fill(fill))
    }

    private func detailRow(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.btTealText)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.btMintFill))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.btInk)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
            Spacer(minLength: 0)
        }
    }

    private func disabledBar(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(.gray)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.06)))
    }
}


