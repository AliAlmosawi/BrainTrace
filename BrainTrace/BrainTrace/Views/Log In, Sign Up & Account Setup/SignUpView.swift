//
//  SignUpView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Sign up · 01 / Create account
struct SignUpView: View {
    @Environment(AuthService.self) private var auth
    @State private var email = ""       // only lives while this page is open
    @State private var password = ""    // never stored; sent only to Firebase
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showIdentity = false

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        BTEyebrow(text: "JOIN BRAIN TRACE")

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Start with curiosity.")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("One account for friendly competition and a little progress every day.")
                                .foregroundStyle(Color.btMuted)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Email").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            TextField("ari@example.com", text: $email)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .btTextFieldStyle()
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Create a password").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            SecureField("Create a password", text: $password)
                                .btTextFieldStyle()
                            Text("Use at least 8 characters.")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                            }
                        }

                        BTCard {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Your learning, your pace")
                                    .bold()
                                    .foregroundStyle(Color.btInk)
                                Text("Choose your interests and difficulty limits next. You can change them anytime.")
                                    .font(.footnote)
                                    .foregroundStyle(Color.btMuted)
                            }
                        }

                        Text("By creating an account, you agree to the Terms and Privacy Policy.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                    .padding()
                }

                VStack(spacing: 12) {
                    Button {
                        createAccount()
                    } label: {
                        if isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text("Create account")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(isLoading)

                    NavigationLink {
                        LoginView()
                    } label: {
                        Text("Already a member? Log in")
                    }
                    .buttonStyle(BTSecondaryButtonStyle())
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: email) { errorMessage = nil }
        .onChange(of: password) { errorMessage = nil }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .navigationDestination(isPresented: $showIdentity) { IdentityView() }
    }

    // Creates the Firebase account, then continues to profile setup.
    private func createAccount() {
        // Account already created (user came back from setup) — just continue.
        if auth.isSignedIn && auth.needsOnboarding {
            showIdentity = true
            return
        }
        errorMessage = nil
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                try await auth.signUp(email: email, password: password)
                showIdentity = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    NavigationStack { SignUpView() }
        .environment(AuthService())
}
