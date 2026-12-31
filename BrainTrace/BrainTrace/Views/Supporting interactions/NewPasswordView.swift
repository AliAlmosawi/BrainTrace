//
//  NewPasswordView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//
//  Feature 1 · Account Setup (Sayed Ali).
//  Figma: Supporting interactions · Choose new password (page 3 of 4).
//  Changes the signed-in player's password with Firebase. Opened from
//  Settings → Change password. (Forgotten passwords use the email link instead.)
//

import SwiftUI

struct NewPasswordView: View {
    @Environment(AuthService.self) private var auth
    @Environment(\.dismiss) private var dismiss

    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showUpdated = false
    @State private var shakes = 0

    private var longEnough: Bool { newPassword.count >= 8 }
    private var matches: Bool { !confirmPassword.isEmpty && newPassword == confirmPassword }
    private var isDifferent: Bool { newPassword != currentPassword }
    private var canSave: Bool {
        !currentPassword.isEmpty && longEnough && matches && isDifferent && !isSaving
    }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Choose a new password")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("Enter your current password first so we know it's you.")
                                .foregroundStyle(Color.btMuted)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Current password").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            BTPasswordField("Current password", text: $currentPassword)
                                .textContentType(.password)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("New password").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            BTPasswordField("New password", text: $newPassword)
                                .textContentType(.newPassword)
                            if !newPassword.isEmpty {
                                rule("At least 8 characters", ok: longEnough)
                                if !currentPassword.isEmpty && !isDifferent {
                                    rule("Different from your current password", ok: false)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Confirm password").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            BTPasswordField("Confirm password", text: $confirmPassword)
                                .textContentType(.newPassword)
                            if !confirmPassword.isEmpty && !matches {
                                BTErrorText(message: "Passwords do not match")
                            }
                        }

                        if let errorMessage {
                            BTErrorText(message: errorMessage)
                                .btShake(shakes)
                        }
                    }
                    .btReadableWidth()
                    .padding()
                    .animation(.default, value: errorMessage)
                }

                VStack {
                    Button {
                        save()
                    } label: {
                        if isSaving { ProgressView().tint(.btActionInk) } else { Text("Update password") }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(!canSave)
                    .opacity(canSave ? 1 : 0.5)
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .navigationDestination(isPresented: $showUpdated) {
            PasswordUpdatedView {
                showUpdated = false
                dismiss()
            }
        }
    }

    private func rule(_ text: String, ok: Bool) -> some View {
        Label(text, systemImage: ok ? "checkmark" : "exclamationmark.circle")
            .font(.footnote)
            .foregroundStyle(ok ? Color.btPrimary : Color.btDanger)
    }

    private func save() {
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await auth.changePassword(current: currentPassword, new: newPassword)
                currentPassword = ""
                newPassword = ""
                confirmPassword = ""
                showUpdated = true
            } catch {
                errorMessage = error.localizedDescription
                shakes += 1
            }
            isSaving = false
        }
    }
}

#Preview {
    NavigationStack { NewPasswordView() }
        .previewEnvironment()
}
