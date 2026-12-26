//
//  AccountSettingsView.swift
//  BrainTrace
//
//  Figma 18 · "Account settings". Opened from Profile → Settings.
//  Integration hub: one place that links the player's own tools
//  from every feature, plus Log out (moved here from the old Profile tab).
//

import SwiftUI

struct AccountSettingsView: View {
    /// Huzaifa's profile view model, shared so Edit profile and Rankings stay in sync with Profile.
    @Bindable var profile: ProfileViewModel

    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo

    @State private var practiceEntry: PracticeFlowView.Entry?
    @State private var showEditProfile = false
    @State private var showSignOut = false
    @State private var errorMessage: String?

    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    BTEyebrow(text: "SETTINGS")
                    Text("Your settings")
                        .font(.largeTitle).bold()
                        .foregroundStyle(Color.btInk)
                    Text(auth.user?.email ?? "")
                        .foregroundStyle(Color.btMuted)
                }

                // Profile (Feature 11 · Huzaifa)
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "PROFILE")
                    BTRowGroup {
                        Button { showEditProfile = true } label: {
                            BTListRow(icon: "pencil", title: "Edit profile",
                                      subtitle: "Name, handle and difficulty limits")
                        }
                        .buttonStyle(.plain)
                        Divider()
                        NavigationLink { RankingsView(viewModel: profile) } label: {
                            BTListRow(icon: "list.number", title: "Community rankings",
                                      subtitle: "Global and friends")
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Learning (Features 7, 8 · Ali Hubail; Feature 10 · Mujtaba)
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "LEARNING")
                    BTRowGroup {
                        NavigationLink { AchievementsShowcaseView() } label: {
                            BTListRow(icon: "rosette", title: "Achievements & progress",
                                      subtitle: "Level, streak, badges and mastery")
                        }
                        .buttonStyle(.plain)
                        Divider()
                        Button { practiceEntry = .coach } label: {
                            BTListRow(icon: "sparkles", title: "AI Coach",
                                      subtitle: "Personal guidance from your answers")
                        }
                        .buttonStyle(.plain)
                        Divider()
                        Button { practiceEntry = .botPractice } label: {
                            BTListRow(icon: "dumbbell", title: "Bot practice",
                                      subtitle: "Solo rounds with adaptive difficulty")
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Admin (Feature 14 · Sayed Ali; Feature 15 · Mujtaba, not built yet)
                if isAdmin {
                    VStack(alignment: .leading, spacing: 10) {
                        BTSectionTitle(text: "ADMIN")
                        BTRowGroup {
                            NavigationLink { AdminQueueView() } label: {
                                BTListRow(icon: "checklist", title: "Review queue",
                                          subtitle: "Reported questions and new quizzes")
                            }
                            .buttonStyle(.plain)
                            Divider()
                            BTListRow(icon: "person.2.badge.gearshape", title: "Admin management",
                                      subtitle: "Reports, subjects and users",
                                      lockReason: "Coming soon · Admin Management (Feature 15)")
                        }
                    }
                }

                // Account (Feature 1 · Sayed Ali)
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "ACCOUNT")
                    BTRowGroup {
                        NavigationLink { NewPasswordView() } label: {
                            BTListRow(icon: "key", title: "Change password",
                                      subtitle: "Needs your current password")
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(spacing: 8) {
                    Button("Log out") { showSignOut = true }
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
        .background(BrainTraceBackground())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .sheet(isPresented: $showEditProfile) { EditProfileSheet(viewModel: profile) }
        .fullScreenCover(item: $practiceEntry) { entry in
            PracticeFlowView(entry: entry)
        }
        // Figma 18 · "Sign out confirmation"
        .alert("Log out?", isPresented: $showSignOut) {
            Button("Log out", role: .destructive) {
                do { try auth.signOut() } catch { errorMessage = error.localizedDescription }
            }
            Button("Stay signed in", role: .cancel) {}
        } message: {
            Text("Return to the welcome screen. You can log back in anytime.")
        }
    }
}

#Preview {
    NavigationStack { AccountSettingsView(profile: ProfileViewModel()) }
        .previewEnvironment()
}
