//
//  MainTabView.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 05/12/2026.
//

import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: AppTab = .home

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                DashboardView(selectedTab: $selectedTab)
            }
            Tab("Play", systemImage: "play.circle", value: AppTab.play) {
                // TODO: replace with Feature 3 (Create & Join Quiz Room)
                PlaceholderTab(title: "Play")
            }
            Tab("Tournaments", systemImage: "trophy", value: AppTab.tournaments) {
                // TODO: replace with Feature 4
                PlaceholderTab(title: "Tournaments")
            }
            Tab("Profile", systemImage: "person", value: AppTab.profile) {
                // TODO: replace with Feature 12
                PlaceholderTab(title: "Profile")
            }
        }
        .tint(Color.btPrimary)
    }
}

struct PlaceholderTab: View {
    let title: String
    var body: some View {
        NavigationStack {
            Text("\(title) – owned by another feature")
                .foregroundStyle(Color.btTextMuted)
                .navigationTitle(title)
        }
    }
}

#Preview { MainTabView() }
