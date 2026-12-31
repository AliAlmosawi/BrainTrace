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
    @Environment(\.dismiss) private var dismiss
    /// Opened from Log in's "New here?" link: going to Log in again just goes back.
    var openedFromLogin = false
    @State private var email = ""       // only lives while this page is open
    @State private var confirmEmail = ""   // a typo would send password resets to someone else
    @State private var password = ""    // never stored; sent only to Firebase
    @State private var agreedToTerms = false
    @State private var showTerms = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showIdentity = false
    @State private var failedAttempts = 0   // drives the shake animation
    @FocusState private var emailFocused: Bool
    @FocusState private var confirmEmailFocused: Bool
    @State private var passwordFocused = false

    /// The account was made and the player came back from profile setup.
    private var accountCreated: Bool { auth.isSignedIn && auth.needsOnboarding }

    private var emailsMatch: Bool {
        let clean = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        return clean(email) == clean(confirmEmail)
    }

    private var passwordLongEnough: Bool { password.count >= 8 }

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
                        .btAppear()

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
                                    .onSubmit { confirmEmailFocused = true }   // Return → confirm email
                                    .btTextFieldStyle()
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Confirm email").font(.subheadline).bold()
                                    .foregroundStyle(Color.btInk)
                                TextField("Type your email again", text: $confirmEmail)
                                    .keyboardType(.emailAddress)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .focused($confirmEmailFocused)
                                    .submitLabel(.next)
                                    .onSubmit { passwordFocused = true }   // Return → password
                                    .btTextFieldStyle()
                                if !confirmEmail.isEmpty && !confirmEmailFocused && !emailsMatch {
                                    BTErrorText(message: "Emails do not match")
                                }
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Create a password").font(.subheadline).bold()
                                    .foregroundStyle(Color.btInk)
                                BTPasswordField("Create a password", text: $password,
                                                isFocused: $passwordFocused)
                                    .textContentType(.newPassword)
                                    .submitLabel(.join)
                                    .onSubmit { if !isLoading { createAccount() } }   // Return → create
                                // Hint turns into a green tick once the 8-character rule is met.
                                Label("Use at least 8 characters.",
                                      systemImage: passwordLongEnough ? "checkmark.circle.fill" : "circle")
                                    .contentTransition(.symbolEffect(.replace))
                                    .font(.footnote)
                                    .foregroundStyle(passwordLongEnough ? Color.btPrimary : Color.btMuted)
                                    .animation(.snappy, value: passwordLongEnough)
                            }
                        }
                        .btShake(failedAttempts)
                        .btAppear(delay: 0.1)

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
                        .btAppear(delay: 0.2)
                    }
                    .btReadableWidth()
                    .padding()
                    .animation(.snappy, value: errorMessage)
                }

                VStack(spacing: 12) {
                    // Not needed again once the account exists.
                    if !accountCreated { termsRow }

                    // Above the buttons, so the keyboard and the buttons never hide it.
                    if let errorMessage {
                        BTErrorText(message: errorMessage)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        createAccount()
                    } label: {
                        if isLoading {
                            ProgressView().tint(.btActionInk)
                        } else {
                            Text(accountCreated ? "Continue" : "Create account")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(isLoading)

                    if openedFromLogin {
                        Button("Already a member? Log in") { dismiss() }
                            .buttonStyle(BTSecondaryButtonStyle())
                    } else {
                        NavigationLink {
                            LoginView(openedFromSignUp: true)
                        } label: {
                            Text("Already a member? Log in")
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
        .onChange(of: confirmEmail) { errorMessage = nil }
        .onChange(of: password) { errorMessage = nil }
        .onChange(of: agreedToTerms) { errorMessage = nil }
        .sheet(isPresented: $showTerms) { TermsView() }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .navigationDestination(isPresented: $showIdentity) { IdentityView() }
    }

    /// The box that has to be ticked, and the blue link that opens the terms.
    private var termsRow: some View {
        HStack(spacing: 4) {
            Button { agreedToTerms.toggle() } label: {
                Image(systemName: agreedToTerms ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(agreedToTerms ? Color.btPrimary : Color.btMuted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("I agree to the Terms of Service")
            .accessibilityValue(agreedToTerms ? "Ticked" : "Not ticked")
            .accessibilityAddTraits(.isToggle)

            // One text with a link in it, so it wraps well at large text sizes.
            Text("I agree to the [Terms of Service](braintrace://terms)")
                .font(.subheadline)
                .foregroundStyle(Color.btInk)
                .tint(.blue)
                .environment(\.openURL, OpenURLAction { _ in
                    showTerms = true
                    return .handled
                })
            Spacer(minLength: 0)
        }
        .disabled(isLoading)
    }

    // Creates the Firebase account, then continues to profile setup.
    private func createAccount() {
        // Account already created (user came back from setup) — just continue.
        if accountCreated {
            showIdentity = true
            return
        }
        guard emailsMatch else {
            errorMessage = "Your emails do not match. Password resets are sent there, so check both."
            failedAttempts += 1
            return
        }
        guard agreedToTerms else {
            errorMessage = "Tick the box to agree to the Terms of Service first."
            failedAttempts += 1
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
                failedAttempts += 1
            }
        }
    }
}

#Preview {
    NavigationStack { SignUpView() }
        .environment(AuthService())
}
