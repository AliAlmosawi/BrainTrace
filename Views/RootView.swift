//
// 
//  Name used to be ContentView.swift but changed it because it's the root of all features
//  BrainTrace
//
//  Created by 202405483 on 23/11/2026.
//

import SwiftUI

// TEMPORARY test menu. Owns the one NavigationStack for the whole app.
// When the real app is ready, it will be replaced
struct RootView: View {
    @State private var showWelcome = false
    @State private var showCreateRoom = false
    @State private var showAdminQueue = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Brain Trace").font(.largeTitle).bold()
                Text("Test menu").font(.footnote)

                Spacer()

                Button {
                    showWelcome = true
                } label: {
                    Text("Welcome").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    showCreateRoom = true
                } label: {
                    Text("Create room").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    showAdminQueue = true
                } label: {
                    Text("Admin queue").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Spacer()
            }
            .controlSize(.large)
            .padding()
            .navigationDestination(isPresented: $showWelcome) { WelcomeView() }
            .navigationDestination(isPresented: $showCreateRoom) { CreateRoomView() }
            .navigationDestination(isPresented: $showAdminQueue) { AdminQueueView() }
        }
    }
}

#Preview {
    RootView()
}
