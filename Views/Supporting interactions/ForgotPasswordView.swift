//
//  ForgotPasswordView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Forgot password (page 1 of 4)
struct ForgotPasswordView: View {
    @State private var email = ""       // only lives while this page is open

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("Forgot your password?")
                        .font(.largeTitle).bold()
                    Text("Enter the email you use for Brain Trace.")

                    Text("Email").font(.subheadline).bold()
                    TextField("Enter your email", text: $email)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Text("Prototype only: use a demo address. No email is sent and no real account is changed.")
                        .font(.footnote)
                }
                .padding()
            }

            VStack {
                NavigationLink {
                    ResetSentView()
                } label: {
                    Text("Send reset link").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
        }
    }
}

#Preview {
    ForgotPasswordView()
}
