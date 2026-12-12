//
//  MainTabView.swift
//  BrainTrace
//
//  The signed-in app: four permanent sections in a bottom tab bar.
//  Each tab owns its own NavigationStack, so screens pushed inside a tab keep
//  the tab bar and the selected tab is always highlighted.
//

import SwiftUI

enum MainTab: Hashable {
    case home, rooms, tournaments, profile
}

struct MainTabView: View {
    @State private var selection: MainTab = .home

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house", value: MainTab.home) {
                NavigationStack { HomeView(selection: $selection) }
            }
            Tab("Rooms", systemImage: "person.3", value: MainTab.rooms) {
                NavigationStack { CreateRoomView(showsCancel: false) }
            }
            Tab("Tournaments", systemImage: "trophy", value: MainTab.tournaments) {
                NavigationStack { TournamentView() }
            }
            Tab("Profile", systemImage: "person.crop.circle", value: MainTab.profile) {
                NavigationStack { ProfileView() }
            }
        }
        .tint(Color.btPrimary)
    }
}

#Preview {
    MainTabView()
        .environment(AuthService())
        .environment(AppState())
        .environment(TournamentStore(seed: Tournament.demoSamples()))
        .environment(DemoSession())
}
