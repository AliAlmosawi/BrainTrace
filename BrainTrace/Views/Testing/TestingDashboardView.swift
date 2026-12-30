//
//  TestingDashboardView.swift
//  BrainTrace
//
//  Developer / demo shortcuts. Everything here goes through the same screens
//  and the same Firebase sign-in as the real app: signed-in features stay
//  locked until a real account is signed in, and admin screens need an admin
//  account (or the clearly labelled demo Player/Admin switch, on top of a
//  signed-in account). Nothing here is reachable from Normal run.
//

import SwiftUI

struct TestingDashboardView: View {
    @Environment(AuthService.self) private var auth
    @Environment(AppState.self) private var appState
    @Environment(DemoSession.self) private var demo

    @State private var stackID = UUID()
    @State private var showWelcome = false
    @State private var showMain = false
    @State private var practiceEntry: PracticeFlowView.Entry?
    @State private var errorMessage: String?

    private var isSignedIn: Bool { auth.isSignedIn }
    private var isAdmin: Bool { appState.isAdmin(auth: auth, demo: demo) }
    private var signInLock: String? { isSignedIn ? nil : "Sign in first (Log in below)" }
    private var adminLock: String? {
        if !isSignedIn { return "Sign in first (Log in below)" }
        return isAdmin ? nil : "Admin only: use an admin account or the switch above"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BrainTraceBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {

                        VStack(alignment: .leading, spacing: 6) {
                            BTEyebrow(text: "TESTING MODE")
                            Text("Testing dashboard")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("Open any screen directly. Signed-in features stay locked until you sign in with a real account.")
                                .foregroundStyle(Color.btMuted)
                        }

                        sessionCard

                        VStack(alignment: .leading, spacing: 10) {
                            BTSectionTitle(text: "ROLE PREVIEW")
                            DemoRoleSwitcher()
                                .disabled(!isSignedIn)
                                .opacity(isSignedIn ? 1 : 0.5)
                            Text("Switches the Tournaments and Admin screens to the admin view. Needs a signed-in account.")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            BTSectionTitle(text: "ACCOUNT SCREENS")
                            BTRowGroup {
                                coverRow("hand.wave", "Welcome page", "The first page new users see") {
                                    showWelcome = true
                                }
                                Divider()
                                linkRow("person.badge.plus", "Sign up", "Create a real Firebase account") {
                                    SignUpView()
                                }
                                Divider()
                                linkRow("arrow.right.circle", "Log in", "Sign in with email and password") {
                                    LoginView()
                                }
                                Divider()
                                linkRow("key", "Forgot password", "Sends a real reset email") {
                                    ForgotPasswordView()
                                }
                                Divider()
                                linkRow("person.text.rectangle", "Profile setup", "Identity, then interests") {
                                    IdentityView()
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            BTSectionTitle(text: "SIGNED-IN FEATURES")
                            BTRowGroup {
                                coverRow("house", "Main dashboard", "Home, Play, Tournaments, Profile",
                                         lock: signInLock) {
                                    showMain = true
                                }
                                Divider()
                                linkRow("person.3", "Create room", "Configure a quiz room",
                                        lock: signInLock) {
                                    CreateRoomView()
                                }
                                Divider()
                                linkRow("trophy", "Tournaments", "Browse, join and manage",
                                        lock: signInLock) {
                                    TournamentView(showsBack: true)
                                }
                                Divider()
                                linkRow("checklist", "Admin dashboard", "Reports, quizzes and AI questions",
                                        lock: adminLock) {
                                    AdminQueueView()
                                }
                                Divider()
                                linkRow("person.2.badge.gearshape", "Admin management", "Reports, subjects and players",
                                        lock: adminLock) {
                                    AdminManagementView()
                                }
                            }
                        }

                        // Integration: teammates' features that no real flow reaches yet
                        VStack(alignment: .leading, spacing: 10) {
                            BTSectionTitle(text: "TEAM FEATURES")
                            BTRowGroup {
                                linkRow("equal.circle", "Tie breaker", "Rehearsal with a sample tie · not saved to your progress",
                                        lock: signInLock) {
                                    TieBreakerView(match: .sample)
                                }
                                Divider()
                                linkRow("rosette", "Achievements & progress", "Level, streak, badges, mastery",
                                        lock: signInLock) {
                                    AchievementsShowcaseView()
                                }
                                Divider()
                                coverRow("sparkles", "AI Coach", "Guidance from your recent answers",
                                         lock: signInLock) {
                                    practiceEntry = .coach
                                }
                                Divider()
                                coverRow("dumbbell", "Bot practice", "Adaptive difficulty with a practice bot",
                                         lock: signInLock) {
                                    practiceEntry = .botPractice
                                }
                                Divider()
                                linkRow("play.circle", "Play hub", "Every play mode in one place",
                                        lock: signInLock) {
                                    PlayView()
                                }
                            }
                        }
                    }
                    .btReadableWidth()
                    .padding()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Brain Trace").font(.headline)
                        .foregroundStyle(Color.btInk)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        appState.mode = nil
                    } label: {
                        Image(systemName: "chevron.backward")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("Change mode")
                    .foregroundStyle(Color.btPrimary)
                }
            }
        }
        .id(stackID)   // changing it rebuilds the stack, popping back to this dashboard
        .fullScreenCover(isPresented: $showWelcome) {
            NavigationStack { WelcomeView() }
                .testingFrame("Welcome page") { showWelcome = false }
        }
        .fullScreenCover(isPresented: $showMain) {
            MainTabView()
                .testingFrame("Main dashboard") { showMain = false }
        }
        .fullScreenCover(item: $practiceEntry) { entry in
            PracticeFlowView(entry: entry)
        }
        // Finishing sign-in / sign-up or signing out returns to this dashboard.
        .onChange(of: auth.isSignedIn && !auth.needsOnboarding) {
            showWelcome = false
            showMain = false
            stackID = UUID()
        }
    }

    // MARK: Pieces

    private var sessionCard: some View {
        BTCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: isSignedIn ? "checkmark.seal" : "person.crop.circle.badge.questionmark")
                        .font(.title3)
                        .foregroundStyle(Color.btPrimary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isSignedIn ? "Signed in" : "Not signed in")
                            .bold()
                            .foregroundStyle(Color.btInk)
                        Text(isSignedIn
                             ? "\(auth.user?.email ?? "") · \(roleText)"
                             : "Use Log in below with a test account.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                }
                if isSignedIn {
                    Button("Sign out") {
                        do { try auth.signOut() } catch { errorMessage = error.localizedDescription }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                }
                if let errorMessage {
                    Text(errorMessage).font(.footnote).foregroundStyle(.red)
                }
            }
        }
    }

    private var roleText: String {
        if auth.isAdmin { return "Admin account" }
        if demo.isAdmin { return "Admin view (demo switch)" }
        return "Standard account"
    }

    /// Pushes a screen onto the dashboard's stack (greyed out with a lock when `lock` is set).
    @ViewBuilder
    private func linkRow<Destination: View>(_ icon: String, _ title: String, _ subtitle: String,
                                            lock: String? = nil,
                                            @ViewBuilder destination: @escaping () -> Destination) -> some View {
        if lock == nil {
            NavigationLink {
                destination()
            } label: {
                BTListRow(icon: icon, title: title, subtitle: subtitle)
            }
            .buttonStyle(.plain)
        } else {
            BTListRow(icon: icon, title: title, subtitle: subtitle, lockReason: lock)
        }
    }

    /// Opens a screen full-screen (used for screens that bring their own navigation).
    @ViewBuilder
    private func coverRow(_ icon: String, _ title: String, _ subtitle: String,
                          lock: String? = nil, action: @escaping () -> Void) -> some View {
        if lock == nil {
            Button(action: action) {
                BTListRow(icon: icon, title: title, subtitle: subtitle)
            }
            .buttonStyle(.plain)
        } else {
            BTListRow(icon: icon, title: title, subtitle: subtitle, lockReason: lock)
        }
    }
}

// MARK: - Testing banner

private extension View {
    /// Adds a slim "TESTING" strip with a Close button above a full-screen test screen.
    func testingFrame(_ title: String, onClose: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            HStack {
                Label("TESTING · \(title.uppercased())", systemImage: "wrench.and.screwdriver")
                    .font(.caption).bold()
                    .tracking(0.8)
                    .foregroundStyle(Color.btPrimary)
                Spacer()
                Button("Exit test", action: onClose)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.btCardTint.ignoresSafeArea(edges: .top))

            self
        }
    }
}

#Preview {
    TestingDashboardView()
        .environment(AuthService())
        .environment(AppState())
        .environment(TournamentStore())
        .environment(PlayerStore.shared)
        .environment(DemoSession())
}
