//
//  ContentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 23/11/2026.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {

            HomeView()
                .tabItem {
                    Label("Home", systemImage: "house")
                }

            PlayView()
                .tabItem {
                    Label("Play", systemImage: "play.circle")
                }

            TournamentView()
                .tabItem {
                    Label("Tournaments", systemImage: "trophy")
                }

            ProfileView()
                .tabItem {
                    Label("Profile", systemImage: "person")
                }
        }
        .tint(.teal)
    }
}

#Preview {
    ContentView()
}
