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
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                // Top bar: logo, app name, "Log in" shortcut
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundStyle(Color.btPrimary)
                    Spacer()
                    Text("Brain Trace")
                        .font(.headline)
                        .foregroundStyle(Color.btInk)
                    Spacer()
                    Button("Log in") { showLogin = true }
                        .foregroundStyle(Color.btPrimary)
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal)
                .padding(.vertical, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Small questions.\nBigger possibilities.")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("Think together. Learn beyond the answer.")
                                .foregroundStyle(Color.btMuted)
                        }

                        // Illustration: the sea header look with a wave at the bottom
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(LinearGradient.btHero)
                            .overlay { BTBubbles().allowsHitTesting(false) }
                            .overlay(alignment: .bottom) {
                                BTWaveEdge().fill(Color.white.opacity(0.18)).frame(height: 56)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .frame(height: 220)
                            .shadow(color: Color.btHeroEnd.opacity(0.3), radius: 12, y: 6)
                            .overlay(
                                HStack(spacing: 28) {
                                    illustrationIcon("brain.head.profile")
                                    illustrationIcon("book")
                                    illustrationIcon("lightbulb")
                                    illustrationIcon("person.2")
                                }
                            )

                        HStack(spacing: 8) {
                            tag("LEARN")
                            tag("INNOVATE")
                            tag("INCLUDE")
                        }

                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "sparkle")
                                .foregroundStyle(Color.btPrimary)
                                .padding(8)
                                .background(Circle().fill(Color.btCardTint))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("A sharper mind, together")
                                    .bold()
                                    .foregroundStyle(Color.btInk)
                                Text("Live knowledge games with friends and AI guidance.")
                                    .font(.footnote)
                                    .foregroundStyle(Color.btMuted)
                            }
                        }

                        Text("Built around quality education, useful innovation and a fairer chance to grow — SDGs 4, 9 & 10.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                    .btReadableWidth()
                    .padding(.horizontal)
                    .padding(.top, 8)
                }

                // Bottom actions
                VStack(spacing: 12) {
                    Button {
                        showSignUp = true
                    } label: {
                        Label("Sign up", systemImage: "arrow.right")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())

                    Button {
                        showLogin = true
                    } label: {
                        Text("Log in")
                    }
                    .buttonStyle(BTSecondaryButtonStyle())

                    Text("Free to learn. Better together.")
                        .font(.caption)
                        .foregroundStyle(Color.btMuted)
                }
                .padding()
            }
        }
        .navigationBarHidden(true)
        .navigationDestination(isPresented: $showSignUp) { SignUpView() }
        .navigationDestination(isPresented: $showLogin) { LoginView() }
    }

    private func illustrationIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.title2)
            .foregroundStyle(Color.btHeroEnd)
            .padding(10)
            .background(Circle().fill(.white))
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.caption).bold()
            .tracking(0.8)
            .foregroundStyle(Color.btPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.btCardTint))
    }
}

#Preview {
    NavigationStack { WelcomeView() }
        .environment(AuthService())
}
