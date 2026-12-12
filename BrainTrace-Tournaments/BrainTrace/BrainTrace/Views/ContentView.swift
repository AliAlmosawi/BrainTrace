//
//  ContentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 23/11/2026.
//

import SwiftUI

struct ContentView: View {
    @State private var selection: AppTab = .home

    var body: some View {
        ZStack {
            HomeView().tabLayer(.home, selection: selection)
            PlayView().tabLayer(.play, selection: selection)
            TournamentView().tabLayer(.tournaments, selection: selection)
            ProfileView().tabLayer(.profile, selection: selection)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TabBar(selection: $selection)
        }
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
}
