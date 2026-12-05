//
//  WelcomeView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//
import SwiftUI

// Figma: 01 / Welcome
// No NavigationStack here: RootView provides it.
struct WelcomeView: View {
    @State private var showSignUp = false
    @State private var showLogin = false

    var body: some View {
        VStack(spacing: 0) {

            // Top bar: logo, app name, "Log in" shortcut
            HStack {
                Image(systemName: "brain.head.profile")
                Spacer()
                Text("Brain Trace").font(.headline)
                Spacer()
                Button("Log in") { showLogin = true }
            }
            .padding()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("Small questions.\nBigger possibilities.")
                        .font(.largeTitle).bold()
                    Text("Think together. Learn beyond the answer.")

                    // Illustration placeholder
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 220)
                        .overlay(
                            HStack(spacing: 24) {
                                Image(systemName: "brain.head.profile")
                                Image(systemName: "book")
                                Image(systemName: "lightbulb")
                                Image(systemName: "person.2")
                            }
                        )

                    HStack {
                        Text("LEARN")
                        Text("INNOVATE")
                        Text("INCLUDE")
                    }
                    .font(.caption).bold()

                    HStack(alignment: .top) {
                        Image(systemName: "sparkle")
                        VStack(alignment: .leading) {
                            Text("A sharper mind, together").bold()
                            Text("Live knowledge games with friends and AI guidance.")
                                .font(.footnote)
                        }
                    }

                    Text("Built around quality education, useful innovation and a fairer chance to grow — SDGs 4, 9 & 10.")
                        .font(.footnote)
                }
                .padding(.horizontal)
            }

            // Bottom actions
            VStack(spacing: 12) {
                Button {
                    showSignUp = true
                } label: {
                    Label("Sign up", systemImage: "arrow.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    showLogin = true
                } label: {
                    Text("Log in").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Text("Free to learn. Better together.").font(.caption)
            }
            .controlSize(.large)
            .padding()
        }
        .navigationDestination(isPresented: $showSignUp) { SignUpView() }
        .navigationDestination(isPresented: $showLogin) { LoginView() }
    }
}

#Preview {
    NavigationStack {WelcomeView()}
}
