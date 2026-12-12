//
//  HomeView.swift
//  BrainTrace
//
//  The dashboard: a greeting, the next tournament, quick actions and a short
//  activity summary. Lives in the Home tab of MainTabView.
//

import SwiftUI

struct HomeView: View {
    /// Lets quick actions jump to another tab.
    @Binding var selection: MainTab

    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo
    @Environment(TournamentStore.self) private var store

    @State private var selectedTournament: UUID?
    @State private var showAdminQueue = false

    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    private var openTournaments: [Tournament] {
        store.tournaments.filter { $0.status == .published || $0.status == .live }
    }

    private var nextTournament: Tournament? {
        openTournaments.min { $0.startsAt < $1.startsAt }
    }

    private var joinedCount: Int {
        openTournaments.filter { store.isJoined($0) }.count
    }

    /// "ari.kim@example.com" → "Ari"
    private var firstName: String? {
        guard let local = auth.user?.email?.split(separator: "@").first,
              let first = local.split(whereSeparator: { ".-_+".contains($0) }).first
        else { return nil }
        // Drop digits so "ari2025" reads as "Ari".
        let name = String(first.prefix(while: { $0.isLetter }))
        return name.count >= 2 ? name.capitalized : nil
    }

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    VStack(alignment: .leading, spacing: 6) {
                        BTEyebrow(text: "WELCOME BACK")
                        Text(firstName.map { "Hi, \($0)." } ?? "Hi there.")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text("What will you explore today?")
                            .foregroundStyle(Color.btMuted)
                    }

                    if let next = nextTournament {
                        VStack(alignment: .leading, spacing: 10) {
                            BTSectionTitle(text: "UP NEXT")
                            FeaturedTournamentCard(
                                tournament: next,
                                buttonTitle: store.isJoined(next) ? "View your place" : "View tournament"
                            ) {
                                selectedTournament = next.id
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        BTSectionTitle(text: "QUICK ACTIONS")
                        LazyVGrid(columns: columns, spacing: 12) {
                            tile("person.3", "Create a room", "Host a quiz for friends") {
                                selection = .rooms
                            }
                            tile("trophy", "Tournaments", "Join shared challenges") {
                                selection = .tournaments
                            }
                        }
                        if isAdmin {
                            Button { showAdminQueue = true } label: {
                                BTActionTile(icon: "checklist", title: "Review queue",
                                             subtitle: "Approve AI-generated questions")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        BTSectionTitle(text: "YOUR ACTIVITY")
                        BTCard {
                            HStack(spacing: 12) {
                                Image(systemName: joinedCount > 0 ? "checkmark.circle" : "sparkle")
                                    .font(.title3)
                                    .foregroundStyle(Color.btPrimary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(joinedCount > 0
                                         ? "\(joinedCount) upcoming tournament\(joinedCount == 1 ? "" : "s")"
                                         : "No tournaments joined yet")
                                        .bold()
                                        .foregroundStyle(Color.btInk)
                                    Text(joinedCount > 0
                                         ? "You’re on the list. See you in the lobby."
                                         : "Pick one above and save your place.")
                                        .font(.footnote)
                                        .foregroundStyle(Color.btMuted)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .navigationDestination(item: $selectedTournament) { id in
            TournamentDetailView(id: id)
        }
        .navigationDestination(isPresented: $showAdminQueue) { AdminQueueView() }
    }

    private func tile(_ icon: String, _ title: String, _ subtitle: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            BTActionTile(icon: icon, title: title, subtitle: subtitle)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { HomeView(selection: .constant(.home)) }
        .environment(AuthService())
        .environment(AppState())
        .environment(TournamentStore(seed: Tournament.demoSamples()))
        .environment(DemoSession())
}
