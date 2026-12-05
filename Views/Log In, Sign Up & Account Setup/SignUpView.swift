//
//  SignUpView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Sign up · 01 / Create account
struct SignUpView: View {
    @State private var email = ""       // only lives while this page is open
    @State private var password = ""    // not stored anywhere

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("JOIN BRAIN TRACE")
                        .font(.caption).bold()

                    Text("Start with curiosity.")
                        .font(.largeTitle).bold()
                    Text("One account for friendly competition and a little progress every day.")

                    Text("Email").font(.subheadline).bold()
                    TextField("Enter your email", text: $email)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Text("Create a password").font(.subheadline).bold()
                    SecureField("Create a password", text: $password)
                        .textFieldStyle(.roundedBorder)
                    Text("Use at least 8 characters.")
                        .font(.footnote)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your learning, your pace").bold()
                        Text("Choose your interests and difficulty limits next. You can change them anytime.")
                            .font(.footnote)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                    Text("By creating an account, you agree to the Terms and Privacy Policy.")
                        .font(.footnote)
                }
                .padding()
            }

            VStack(spacing: 12) {
                NavigationLink {
                    IdentityView()                    // Create account goes here
                } label: {
                    Text("Create account").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                NavigationLink {
                    LoginView()
                } label: {
                    Text("Already a member? Log in").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding()
        }
    }
}

#Preview {
    SignUpView()
}
