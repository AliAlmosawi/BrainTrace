//
//  LoginView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: 02 / Log in → Dashboard
struct LoginView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss
    /// Opened from Sign up's "Already a member?" link: going to Sign up again just goes back.
    var openedFromSignUp = false
    @State private var email = ""       // only lives while this page is open
    @State private var password = ""    // never stored; sent only to Firebase
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showForgotPassword = false
    @State private var failedAttempts = 0   // drives the shake animation
    @FocusState private var emailFocused: Bool
    @State private var passwordFocused = false

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        BTEyebrow(text: "WELCOME BACK")

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Pick up your trace.")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("Log in to play, learn, and keep your progress.")
                                .foregroundStyle(Color.btMuted)
                        }
                        .btAppear()

                        // Dark hero info card
                        VStack(alignment: .leading, spacing: 10) {
                            Text("A little curiosity.\nA new possibility.")
                                .font(.title2).bold()
                                .foregroundStyle(.white)
                            Text("Your rooms, learning history, and AI Coach — together again.")
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(LinearGradient.btHero)
                        )
                        .btAppear(delay: 0.1)

                        VStack(alignment: .leading, spacing: 18) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Email").font(.subheadline).bold()
                                    .foregroundStyle(Color.btInk)
                                TextField("ari@example.com", text: $email)
                                    .keyboardType(.emailAddress)
                                    .textContentType(.emailAddress)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .focused($emailFocused)
                                    .submitLabel(.next)
                                    .onSubmit { passwordFocused = true }   // Return → password
                                    .btTextFieldStyle()
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Password").font(.subheadline).bold()
                                    .foregroundStyle(Color.btInk)
                                BTPasswordField("Enter your password", text: $password,
                                                isFocused: $passwordFocused)
                                    .textContentType(.password)
                                    .submitLabel(.go)
                                    .onSubmit { if !isLoading { logIn() } }   // Return → log in
                            }
                        }
                        .btShake(failedAttempts)
                        .btAppear(delay: 0.2)

                        HStack {
                            Spacer()
                            Button("Forgot password?") {
                                showForgotPassword = true
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.btPrimary)
                        }
                        .btAppear(delay: 0.2)
                    }
                    .btReadableWidth()
                    .padding()
                    .animation(.snappy, value: errorMessage)
                }

                VStack(spacing: 12) {
                    // Above the buttons, so the keyboard and the buttons never hide it.
                    if let errorMessage {
                        BTErrorText(message: errorMessage)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        logIn()
                    } label: {
                        if isLoading {
                            ProgressView().tint(.btActionInk)
                        } else {
                            Text("Log in")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(isLoading)

                    if openedFromSignUp {
                        Button("New here? Sign up") { dismiss() }
                            .buttonStyle(BTSecondaryButtonStyle())
                    } else {
                        NavigationLink {
                            SignUpView(openedFromLogin: true)
                        } label: {
                            Text("New here? Sign up")
                        }
                        .buttonStyle(BTSecondaryButtonStyle())
                    }
                }
                .padding()
                .btAppear(delay: 0.3)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: email) { errorMessage = nil }
        .onChange(of: password) { errorMessage = nil }
        .navigationDestination(isPresented: $showForgotPassword) {
            // Setting this to false pops the whole reset flow back to Log in.
            ForgotPasswordView { showForgotPassword = false }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
    }

    // On success RootView sees the signed-in user and switches to Home.
    private func logIn() {
        errorMessage = nil
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                try await auth.signIn(email: email, password: password)
            } catch {
                errorMessage = error.localizedDescription
                failedAttempts += 1
            }
        }
    }
}

#Preview {
    NavigationStack { LoginView() }
        .environment(AuthService())
}
