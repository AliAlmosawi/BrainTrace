//
//  NewPasswordView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Choose new password (page 3 of 4)
struct NewPasswordView: View {
    @State private var newPassword = ""
    @State private var confirmPassword = ""

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        Text("Choose a new password")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("New password").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            SecureField("New password", text: $newPassword)
                                .btTextFieldStyle()
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Confirm password").font(.subheadline).bold()
                                .foregroundStyle(Color.btInk)
                            SecureField("Confirm password", text: $confirmPassword)
                                .btTextFieldStyle()
                        }

                        // The "Passwords do not match" error from Figma comes in Sprint 3.
                    }
                    .padding()
                }

                VStack {
                    NavigationLink {
                        PasswordUpdatedView()
                    } label: {
                        Text("Update password")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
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
    }
}

#Preview {
    NavigationStack { NewPasswordView() }
}
