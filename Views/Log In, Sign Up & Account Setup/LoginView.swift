//
//  LoginView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: 02 / Log in → Dashboard
struct LoginView: View {
    @State private var email = ""       // only lives while this page is open
    @State private var password = ""    // not stored anywhere

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("WELCOME BACK")
                        .font(.caption).bold()

                    Text("Pick up your trace.")
                        .font(.largeTitle).bold()
                    Text("Log in to play, learn, and keep your progress.")

                    // Info card
                    VStack(alignment: .leading, spacing: 8) {
                        Text("RETURN TO LEARNING").font(.caption).bold()
                        Text("A little curiosity.\nA new possibility.")
                            .font(.title2).bold()
                        Text("Your rooms, learning history, and AI Coach — together again.")
                            .font(.footnote)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                    Text("Email").font(.subheadline).bold()
                    TextField("Enter your email", text: $email)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Text("Password").font(.subheadline).bold()
                    SecureField("Enter your password", text: $password)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        Spacer()
                        NavigationLink("Forgot password?") {
                            ForgotPasswordView()
                        }
                        .font(.footnote)
                    }
                }
                .padding()
            }

            VStack(spacing: 12) {
                Button {
                    // TODO: go to the Dashboard (Feature 2)
                } label: {
                    Text("Log in").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                NavigationLink {
                    SignUpView()
                } label: {
                    Text("New here? Sign up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Sign up") {
                    SignUpView()
                }
            }
        }
    }
}

#Preview {
    LoginView()
}
