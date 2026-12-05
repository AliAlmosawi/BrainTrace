//
//  NewPasswordView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Choose new password (page 3 of 4)
struct NewPasswordView: View {
    @State private var newPassword = ""        // not stored anywhere
    @State private var confirmPassword = ""    // not stored anywhere

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("Choose a new password")
                        .font(.largeTitle).bold()

                    Text("New password").font(.subheadline).bold()
                    SecureField("New password", text: $newPassword)
                        .textFieldStyle(.roundedBorder)

                    Text("Confirm password").font(.subheadline).bold()
                    SecureField("Confirm password", text: $confirmPassword)
                        .textFieldStyle(.roundedBorder)

                    // The "Passwords do not match" error from Figma comes in Sprint 3.
                }
                .padding()
            }

            VStack {
                NavigationLink {
                    PasswordUpdatedView()
                } label: {
                    Text("Update password").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
        }
    }
}

#Preview {
    NewPasswordView()
}
