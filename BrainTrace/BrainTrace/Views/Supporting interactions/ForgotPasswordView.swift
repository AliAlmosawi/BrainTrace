//
//  ForgotPasswordView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Forgot password (page 1 of 4)
struct ForgotPasswordView: View {
    @State private var email = ""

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
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .btTextFieldStyle()
                        }

                        BTCard {
                            Text("Prototype only: use a demo address. No email is sent and no real account is changed.")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }
                    }
                    .padding()
                }

                VStack {
                    NavigationLink {
                        ResetSentView()
                    } label: {
                        Text("Send reset link")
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
    NavigationStack { ForgotPasswordView() }
}
