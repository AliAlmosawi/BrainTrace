//
//  ResetSentView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Reset email sent (page 2 of 4)
// The new password is chosen on Firebase's web page opened from the email.
struct ResetSentView: View {
    let email: String
    /// Pops back to the Log in page that opened the reset flow.
    /// When nil, a Log in page is pushed instead.
    var onBackToLogin: (() -> Void)? = nil

    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @State private var showLogin = false
    @State private var isResending = false
    @State private var statusMessage: String?

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        ZStack {
                            Circle()
                                .fill(Color.btCardTint)
                                .frame(width: 72, height: 72)
                            Image(systemName: "envelope")
                                .font(.title)
                                .foregroundStyle(Color.btPrimary)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Check your email")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("If an account exists for \(email), we've sent a link to reset your password.")
                                .foregroundStyle(Color.btMuted)
                        }

                        BTCard {
                            Text("Open the link, choose a new password, then log in with it. Can't find the email? Check your spam folder.")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }

                        if let statusMessage {
                            Text(statusMessage)
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }
                    }
                    .btReadableWidth()
                    .padding()
                }

                VStack(spacing: 12) {
                    Button {
                        if let onBackToLogin {
                            onBackToLogin()
                        } else {
                            showLogin = true
                        }
                    } label: {
                        Text("Back to log in")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())

                    Button {
                        resend()
                    } label: {
                        if isResending {
                            ProgressView()
                        } else {
                            Text("Resend email")
                        }
                    }
                    .buttonStyle(BTSecondaryButtonStyle())
                    .disabled(isResending)

                    Button("Try a different email") {
                        dismiss()
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showLogin) { LoginView() }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
    }

    private func resend() {
        statusMessage = nil
        isResending = true
        Task {
            defer { isResending = false }
            do {
                try await auth.sendPasswordReset(email: email)
                statusMessage = "Sent again."
            } catch {
                statusMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    NavigationStack { ResetSentView(email: "ari@example.com") }
        .environment(AuthService())
}
