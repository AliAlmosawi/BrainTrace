//
//  AccountSettingsView.swift
//  BrainTrace
//
//  Figma 18 · "Account settings". Opened from Profile → Settings.
//  Integration hub: one place that links the player's own tools
//  from every feature, plus Log out (moved here from the old Profile tab).
//  Admins open it from their own Settings tab and see only the parts that apply to them
//  (appearance, sound, password and Log out); their admin tools have their own tabs.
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
    // A6 · Game Effects
    @AppStorage(GameEffects.soundsKey) private var soundsOn = true
    @AppStorage(GameEffects.hapticsKey) private var hapticsOn = true
    @AppStorage(AppAppearance.storageKey) private var appearance = ""   // "" = not chosen yet
    @Environment(\.colorScheme) private var colorScheme

    /// Shows the look that's on right now; picking one saves it.
    private var appearanceChoice: Binding<AppAppearance> {
        Binding(
            get: { AppAppearance(rawValue: appearance) ?? (colorScheme == .dark ? .dark : .light) },
            set: { appearance = $0.rawValue }
        )
    }

    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    BTEyebrow(text: "SETTINGS")
                    Text(isAdmin ? "Admin settings" : "Your settings")
                        .font(.largeTitle).bold()
                        .foregroundStyle(Color.btInk)
                    Text(auth.user?.email ?? "")
                        .foregroundStyle(Color.btMuted)
                }

                // Player-only parts: admins don't play, so they don't get these.
                if !isAdmin {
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
                                BTListRow(icon: "dumbbell", title: "Practice",
                                          subtitle: "Solo rounds with adaptive difficulty")
                            }
                            .buttonStyle(.plain)
                            Divider()
                            // A5 · Study Reminders
                            NavigationLink { StudyRemindersView() } label: {
                                BTListRow(icon: "bell", title: "Study reminders",
                                          subtitle: StudyReminders.shared.isEnabled
                                            ? "Daily at " + StudyReminders.shared.timeToday.formatted(date: .omitted, time: .shortened)
                                            : "Off")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                }

                // Appearance: Sand & sea (Light) or Deep ocean (Dark)
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "APPEARANCE")
                    BTRowGroup {
                        Picker("Appearance", selection: appearanceChoice) {
                            ForEach(AppAppearance.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                // A6 · Game Effects
                VStack(alignment: .leading, spacing: 10) {
                    BTSectionTitle(text: "SOUND & EFFECTS")
                    BTRowGroup {
                        Toggle(isOn: $soundsOn) {
                            Label("Sounds", systemImage: "speaker.wave.2")
                                .foregroundStyle(Color.btInk)
                        }
                        .tint(Color.btPrimary)
                        Divider()
                        Toggle(isOn: $hapticsOn) {
                            Label("Vibration", systemImage: "iphone.radiowaves.left.and.right")
                                .foregroundStyle(Color.btInk)
                        }
                        .tint(Color.btPrimary)
                    }
                    Text("Sounds follow your phone's silent switch. Confetti is off when Reduce Motion is on.")
                        .font(.caption)
                        .foregroundStyle(Color.btMuted)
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
                        // A4 · Cloud Progress Sync: tap to check the cloud copy again (players only).
                        if !isAdmin {
                            Divider()
                            Button { PlayerStore.shared.syncNow() } label: {
                                BTListRow(icon: "icloud", title: "Cloud progress sync",
                                          subtitle: PlayerStore.shared.cloudStatus.text)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Syncs your progress now")
                        }
                    }
                }

                VStack(spacing: 8) {
                    Button("Log out") { showSignOut = true }
                        .buttonStyle(BTSecondaryButtonStyle())
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(Color.btDanger)
                    }
                }
            }
            .btReadableWidth()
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
        .navigationDestination(item: $practiceEntry) { entry in
            // Pushed (not a full-screen cover) so the tab bar stays visible.
            PracticeFlowView(entry: entry)
                .navigationBarBackButtonHidden(true)
                .toolbar(.hidden, for: .navigationBar)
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
