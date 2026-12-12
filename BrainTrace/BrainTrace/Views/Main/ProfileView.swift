//
//  ProfileView.swift
//  BrainTrace
//
//  Account tab: who is signed in, admin tools (admins only) and Sign out.
//

import SwiftUI

struct ProfileView: View {
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo

    @State private var errorMessage: String?

    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }
    private var email: String { auth.user?.email ?? "" }

    private var initials: String {
        String(email.prefix(2)).uppercased()
    }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    // Avatar + identity
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color.btCardTint)
                                .frame(width: 96, height: 96)
                            Text(initials.isEmpty ? "BT" : initials)
                                .font(.title).bold()
                                .foregroundStyle(Color.btPrimary)
                        }
                        Text(email)
                            .font(.headline)
                            .foregroundStyle(Color.btInk)
                        Text(isAdmin ? "Admin account" : "Learner account")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.btPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.btCardTint))
                    }
                    .frame(maxWidth: .infinity)

                    if isAdmin {
                        VStack(alignment: .leading, spacing: 10) {
                            BTSectionTitle(text: "ADMIN")
                            NavigationLink {
                                AdminQueueView()
                            } label: {
                                BTRowGroup {
                                    BTListRow(icon: "checklist",
                                              title: "Review queue",
                                              subtitle: "Approve AI-generated questions")
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        BTSectionTitle(text: "ACCOUNT")
                        BTRowGroup {
                            HStack {
                                Text("Email").foregroundStyle(Color.btMuted)
                                Spacer()
                                Text(email).foregroundStyle(Color.btInk)
                            }
                            .font(.subheadline)
                        }
                    }

                    VStack(spacing: 8) {
                        Button {
                            do {
                                try auth.signOut()
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        } label: {
                            Text("Sign out")
                        }
                        .buttonStyle(BTSecondaryButtonStyle())

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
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
    NavigationStack { ProfileView() }
        .environment(AuthService())
        .environment(AppState())
        .environment(DemoSession())
}
