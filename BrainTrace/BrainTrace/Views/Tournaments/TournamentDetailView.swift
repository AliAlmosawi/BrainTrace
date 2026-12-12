//
//  TournamentDetailView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//  Restyled to the Brain Trace theme (Theme.swift).
//

import SwiftUI

struct TournamentDetailView: View {
    let id: UUID

    @Environment(TournamentStore.self) private var store
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo

    @State private var showLeaveConfirm = false
    @State private var showCancelConfirm = false
    @State private var errorMessage: String?

    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    private var tournament: Tournament? {
        store.tournaments.first { $0.id == id }
    }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            if let t = tournament {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(t.title)
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text(t.scheduleLine)
                                .foregroundStyle(Color.btMuted)
                        }

                        if isAdmin {
                            adminContent(t)
                        } else {
                            playerContent(t)
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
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

    // MARK: Player view

    @ViewBuilder
    private func playerContent(_ t: Tournament) -> some View {
        let joined = store.isJoined(t)

        BTCard {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: joined ? "checkmark.circle" : "person.2")
                    .font(.title3)
                    .foregroundStyle(Color.btPrimary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle(t, joined: joined))
                        .bold()
                        .foregroundStyle(Color.btInk)
                    Text("\(t.participantCount) of \(t.capacity) places filled · Entry is free")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
            }
        }

        Text(t.featuredSummary)
            .font(.footnote)
            .foregroundStyle(Color.btMuted)
            .fixedSize(horizontal: false, vertical: true)

        BTCard(tint: .white) {
            VStack(alignment: .leading, spacing: 14) {
                detailRow("checklist", "\(t.questionCount) questions · ~\(t.durationMinutes) minutes", t.subject)
                Divider().background(Color.btPrimary.opacity(0.1))
                detailRow("slider.horizontal.3", "Levels \(t.minLevel)–\(t.maxLevel)", "Your ceiling stays in place.")
                Divider().background(Color.btPrimary.opacity(0.1))
                detailRow("scalemass", "Fair final standings", "Equal scores share a place.")
            }
        }

        if t.status == .published {
            if joined {
                disabledBar(t.lobbyOpensText)
                Button("Leave tournament") { showLeaveConfirm = true }
                    .buttonStyle(BTSecondaryButtonStyle())
            } else if t.isFull {
                disabledBar("Tournament full")
            } else {
                Button("Join tournament") {
                    do { try store.join(t) } catch { errorMessage = error.localizedDescription }
                }
                .buttonStyle(BTPrimaryButtonStyle())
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
        // Dark hero card, same look as the info card on LoginView.
        VStack(alignment: .leading, spacing: 8) {
            Text(t.participantCount == 0 ? "Ready for the first learner" : "\(t.participantCount) learners so far")
                .font(.title2).bold()
                .foregroundStyle(.white)
            Group {
                Text("\(t.participantCount) / \(t.capacity) places filled")
                Text(t.scheduleLine)
                Text("\(t.subject) · Levels \(t.minLevel)–\(t.maxLevel) · \(t.questionCount) questions")
            }
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.85))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.btPrimaryDark)
        )

        BTCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("Invite code · \(t.inviteCode)")
                    .bold()
                    .foregroundStyle(Color.btInk)
                Text("Share this demo code with your learning circle.")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
        }

        switch t.status {
        case .cancelled:
            Text("This tournament has been cancelled.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        case .completed:
            Text("This tournament has finished.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        default:
            Button("Cancel tournament") { showCancelConfirm = true }
                .buttonStyle(BTSecondaryButtonStyle())
        }
    }

    // MARK: Helpers

    private func detailRow(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.btPrimary)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.btCardTint)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                    .foregroundStyle(Color.btInk)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            Spacer(minLength: 0)
        }
    }

    /// Non-tappable status bar shaped like the app's buttons.
    private func disabledBar(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .foregroundStyle(Color.btMuted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.btPrimary.opacity(0.08))
            )
    }
}

#Preview {
    let store = TournamentStore(seed: Tournament.demoSamples())
    NavigationStack { TournamentDetailView(id: store.tournaments[0].id) }
        .environment(store)
        .environment(DemoSession())
        .environment(AppState())
        .environment(AuthService())
}
