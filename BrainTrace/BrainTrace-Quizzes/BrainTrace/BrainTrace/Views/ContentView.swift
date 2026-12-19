//
//  ContentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 23/11/2026.
//

import SwiftUI
import Combine

struct ContentView: View {
    @EnvironmentObject private var store: TournamentStore
    @EnvironmentObject private var session: DemoSession
    @EnvironmentObject private var quiz: QuizStore

    @State private var selection: AppTab = .home
    @State private var shownNotice: TournamentNotice?

    /// Notices are for players. Admins don't see them.
    private var pendingNotice: TournamentNotice? {
        session.isAdmin ? nil : store.notices.first { !$0.seen }
    }

    /// Inside a quiz room the tab bar steps aside so it can't cover the buttons.
    private var hidesTabBar: Bool {
        selection == .play && quiz.room != nil
    }

    var body: some View {
        ZStack {
            HomeView().tabLayer(.home, selection: selection)
            PlayView().tabLayer(.play, selection: selection)
            TournamentView().tabLayer(.tournaments, selection: selection)
            ProfileView().tabLayer(.profile, selection: selection)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !hidesTabBar {
               TabBar(selection: $selection)
            }
        }
        // Runs when the app opens and whenever a new notice appears.
        .onChange(of: pendingNotice?.id, initial: true) {
            if shownNotice == nil { shownNotice = pendingNotice }
        }
        .sheet(item: $shownNotice) { notice in
            NoticeSheet(notice: notice)
                .environmentObject(store)
                .presentationDetents([.medium])
        }
    }
}

struct NoticeSheet: View {
    let notice: TournamentNotice

    @EnvironmentObject private var store: TournamentStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "bell.badge")
                .font(.system(size: 34))
                .foregroundColor(.btTealText)

            Text("Tournament cancelled")
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(.btInk)

            Text(notice.tournamentTitle)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.btTealText)

            Text(notice.message)
                .font(.system(size: 14))
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)

            Spacer(minLength: 8)

            Button("OK") { dismiss() }
                .buttonStyle(BTButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppBackground())
        .onDisappear { store.markSeen(notice) }   // also covers swiping the sheet away
    }
}

private extension View {
    func tabLayer(_ tab: AppTab, selection: AppTab) -> some View {
        self
            .opacity(selection == tab ? 1 : 0)
            .allowsHitTesting(selection == tab)
            .accessibilityHidden(selection != tab)
    }
}

#Preview {
    ContentView()
        .environmentObject(TournamentStore(seed: Tournament.demoSamples()))
        .environmentObject(DemoSession())
        .environmentObject(QuizStore())
}
