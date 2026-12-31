//
//  ForgotPasswordView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Forgot password (page 1 of 4)
// Sends a real Firebase password-reset email.
struct ForgotPasswordView: View {
    /// Supplied by LoginView to pop back to it. When nil (e.g. opened from the
    /// another screen), "Back to log in" opens a Log in page instead.
    var onBackToLogin: (() -> Void)? = nil

    @Environment(AuthService.self) private var auth
    @State private var email = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showSent = false

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Forgot your password?")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("Enter the email you use for Brain Trace.")
                                .foregroundStyle(Color.btMuted)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Email").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            TextField("Enter your email", text: $email)
                                .keyboardType(.emailAddress)
                                .textContentType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.send)
                                .onSubmit { if !isLoading { sendLink() } }   // Return → send
                                .btTextFieldStyle()
                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.footnote)
                                    .foregroundStyle(Color.btDanger)
                            }
                        }

                        BTCard {
                            Text("We'll email you a link. Open it to choose a new password, then come back and log in.")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }
                    }
                    .btReadableWidth()
                    .padding()
                }

                VStack {
                    Button {
                        sendLink()
                    } label: {
                        if isLoading {
                            ProgressView().tint(.btActionInk)
                        } else {
                            Text("Send reset link")
                        }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(isLoading)
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: email) { errorMessage = nil }
        .navigationDestination(isPresented: $showSent) {
            ResetSentView(email: email, onBackToLogin: onBackToLogin)
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
    }

    private func sendLink() {
        errorMessage = nil
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                try await auth.sendPasswordReset(email: email)
                showSent = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    NavigationStack { ForgotPasswordView() }
        .environment(AuthService())
}
