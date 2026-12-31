//
//  ProfileView.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import SwiftUI

enum ProfileRoute: Hashable {
    case mastery, rankings
}

// Integration: no NavigationStack here — the Profile tab (MainTabView) owns it.
struct ProfileView: View {
    @State private var viewModel = ProfileViewModel()
    @State private var showSettings = false
    @State private var showEdit = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
            BTPageHeader(title: "Your learning trace") {
                Button("Settings") { showSettings = true }
                    .buttonStyle(BTHeaderButtonStyle())
            }
            VStack(alignment: .leading, spacing: 18) {
                identityCard
                statsCard
                badgesSection
                challengeSection
                rankingsLink
            }
            .btReadableWidth()
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
            }
        }
        .ignoresSafeArea(edges: .top)
        .btScreenBackground()
        .toolbar(.hidden, for: .navigationBar)              // the sea header shows the app name
        .navigationDestination(for: ProfileRoute.self) { route in
            switch route {
            case .mastery:  MasteryView(viewModel: viewModel)
            case .rankings: RankingsView(viewModel: viewModel)
            }
        }
        // Integration: Settings hub (Figma 18 · Account settings)
        .navigationDestination(isPresented: $showSettings) {
            AccountSettingsView(profile: viewModel)
        }
        .sheet(isPresented: $showEdit) { EditProfileSheet(viewModel: viewModel) }
    }

    // MARK: Sections

    private var identityCard: some View {
        HStack(spacing: 12) {
            Button { showEdit = true } label: { PlayerAvatar(size: 56) }
                .buttonStyle(.plain)
                .accessibilityLabel("Change avatar")
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.profile.displayName)
                    .font(.headline)
                    .foregroundStyle(Color.btTextDark)
                Text("\(viewModel.profile.handle) · Level \(viewModel.profile.level)")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
                Text(viewModel.profile.subjects)
                    .font(.caption2)
                    .foregroundStyle(Color.btTextMuted)
            }
            Spacer()
            Button { showEdit = true } label: {
                Image(systemName: "square.and.pencil")
                    .foregroundStyle(Color.btPrimary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Edit profile")
        }
        .btCard()
    }

    private var statsCard: some View {
        VStack(spacing: 12) {
            HStack {
                // Integration: real numbers from the player's finished matches
                StatBlock(value: "\(viewModel.profile.matches)", label: "Matches")
                StatBlock(value: viewModel.hasPlayed ? "\(viewModel.profile.accuracy)%" : "–", label: "Accuracy")
                StatBlock(value: viewModel.profile.streakDays == 1 ? "1 day" : "\(viewModel.profile.streakDays) days",
                          label: "Streak")
            }
            Divider()
            NavigationLink(value: ProfileRoute.mastery) {
                HStack(spacing: 10) {
                    Image(systemName: "chart.bar.fill")
                        .foregroundStyle(Color.btPrimary)
                        .frame(width: 36, height: 36)
                        .background(Color.btMint, in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Mastery & progress")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text(viewModel.hasPlayed ? "Logic, Science, History and Tech"
                                                 : "Fills in as you play")
                            .font(.caption)
                            .foregroundStyle(Color.btTextMuted)
                    }
                    Spacer()
                    Text("View →")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                }
            }
            .buttonStyle(.plain)
            Divider()
            // Feature 10: badges one tap from Profile (before, only via Settings).
            NavigationLink { AchievementsShowcaseView() } label: {
                HStack(spacing: 10) {
                    Image(systemName: "rosette")
                        .foregroundStyle(Color.btPrimary)
                        .frame(width: 36, height: 36)
                        .background(Color.btMint, in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Achievements & badges")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text("\(PlayerStore.shared.unlockedAchievements.count) of \(PlayerStore.shared.achievements.count) unlocked")
                            .font(.caption)
                            .foregroundStyle(Color.btTextMuted)
                    }
                    Spacer()
                    Text("View →")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                }
            }
            .buttonStyle(.plain)
        }
        .btCard()
    }

    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Earned, not given")
                    .font(.headline)
                    .foregroundStyle(Color.btTextDark)
                Spacer()
                Text(viewModel.badges.count == 1 ? "1 badge" : "\(viewModel.badges.count) badges")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
            if viewModel.badges.isEmpty {
                Text("No badges yet. Win a match, keep a streak or finish a tournament to earn your first one.")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .btCard()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(viewModel.badges) { BadgeTile(badge: $0).frame(width: 104) }
                    }
                }
            }
        }
    }

    private func levelName(_ level: Int) -> String {
        (Difficulty(rawValue: level) ?? .easy).title
    }

    private var challengeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your challenge limits")
                .font(.headline)
                .foregroundStyle(Color.btTextDark)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Adaptive range")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(Tournament.levelText(viewModel.profile.startingLevel, viewModel.profile.ceilingLevel))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                }
                // A slider needs a real range (it crashes without one): when the lowest level
                // is already Expert there's nothing to slide.
                if viewModel.profile.startingLevel < 4 {
                    Slider(value: $viewModel.ceilingSliderValue,
                           in: Double(viewModel.profile.startingLevel)...4, step: 1)
                        .tint(Color.btPrimary)
                        .accessibilityLabel("Challenge ceiling")
                        .accessibilityValue(levelName(viewModel.profile.ceilingLevel))
                } else {
                    Slider(value: .constant(4), in: 1...4, step: 1)
                        .tint(Color.btPrimary)
                        .disabled(true)
                        .accessibilityLabel("Challenge ceiling")
                        .accessibilityValue(levelName(4))
                }
                HStack {
                    // The slider starts at the player's own lowest level.
                    Text(levelName(viewModel.profile.startingLevel < 4 ? viewModel.profile.startingLevel : 1))
                    Spacer()
                    Text(levelName(4))
                }
                .font(.caption2)
                .foregroundStyle(Color.btTextMuted)
                Text("Practice stays inside your range. You can change it anytime.")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
            }
            .btCard()

            Button { showEdit = true } label: {
                Text("Edit interests & learning preferences →")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
        }
    }

    private var rankingsLink: some View {
        NavigationLink(value: ProfileRoute.rankings) {
            HStack(spacing: 12) {
                Image(systemName: "list.number")
                    .foregroundStyle(Color.btPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.btMint, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Community rankings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btTextDark)
                    Text(viewModel.rankingsLinkDetail)
                        .font(.caption)
                        .foregroundStyle(Color.btTextMuted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
            }
            .btCard()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Edit profile (sub-task 4: edit handle and difficulty preferences)
struct EditProfileSheet: View {
    @Bindable var viewModel: ProfileViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showAvatarPicker = false
    /// Edited here and only saved when valid (Feature 1 · Sayed Ali).
    @State private var handle = ""
    @State private var availability: HandleAvailability?
    @State private var isSaving = false
    @State private var saveError: String?
    /// The settings when the sheet opened, so Cancel can undo every change.
    @State private var original: PlayerSettings?

    private var handleIsValid: Bool { handle.isEmpty || HandleRules.isValid(handle) }
    private var handleChanged: Bool {
        HandleService.key(handle) != HandleService.key(viewModel.player.settings.handle)
    }

    var body: some View {
        @Bindable var player = viewModel.player
        NavigationStack {
            Form {
                Section("Identity") {
                    Button { showAvatarPicker = true } label: {
                        HStack(spacing: 12) {
                            PlayerAvatar(size: 44)
                            Text(player.settings.avatar == nil ? "Choose avatar" : "Change avatar")
                                .foregroundStyle(Color.btPrimary)
                        }
                    }
                    // Integration: saved to the player's account (PlayerStore)
                    TextField("Display name", text: $player.settings.displayName)
                    TextField("Handle", text: $handle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !handleIsValid {
                        Label(HandleRules.rule, systemImage: "exclamationmark.circle")
                            .font(.footnote)
                            .foregroundStyle(Color.btDanger)
                    } else if handleChanged && !handle.isEmpty && availability == .taken {
                        Label("\(HandleRules.normalized(handle)) is taken. Try another one.",
                              systemImage: "xmark.circle")
                            .font(.footnote)
                            .foregroundStyle(Color.btDanger)
                    }
                    if let saveError {
                        Text(saveError).font(.footnote).foregroundStyle(Color.btDanger)
                    }
                }
                .listRowBackground(Color.btSurface)
                // Feature 1/11: interests can be changed after setup too.
                Section("Interests") {
                    ForEach(QuizSubject.allCases) { subject in
                        Toggle(subject.rawValue, isOn: Binding(
                            get: { player.settings.interests.contains(subject.rawValue) },
                            set: { on in
                                var chosen = player.settings.interests.filter { $0 != subject.rawValue }
                                if on { chosen.append(subject.rawValue) }
                                // Keep the same order as the subjects.
                                player.settings.interests = QuizSubject.allCases.map(\.rawValue).filter(chosen.contains)
                            }))
                        .tint(Color.btPrimary)
                    }
                }
                .listRowBackground(Color.btSurface)
                Section("Difficulty preferences") {
                    Stepper("Lowest level: \((Difficulty(rawValue: player.settings.startingLevel) ?? .easy).title)",
                            value: $player.settings.startingLevel,
                            in: 1...player.settings.ceilingLevel)
                    Stepper("Challenge ceiling: \((Difficulty(rawValue: player.settings.ceilingLevel) ?? .expert).title)",
                            value: $player.settings.ceilingLevel,
                            in: player.settings.startingLevel...4)
                }
                .listRowBackground(Color.btSurface)
            }
            .btListStyle()
            .sheet(isPresented: $showAvatarPicker) {
                AvatarPickerView(avatar: $player.settings.avatar)
            }
            .interactiveDismissDisabled(isSaving)
            .navigationTitle("Edit profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Name, avatar and levels save as you edit, so Cancel puts them back.
                    Button("Cancel") {
                        if let original { viewModel.player.settings = original }
                        dismiss()
                    }
                    .disabled(isSaving)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Done") { saveAndClose() }
                            .disabled(!handleIsValid || (handleChanged && availability == .taken))
                    }
                }
            }
            .onAppear {
                handle = player.settings.handle
                if original == nil { original = player.settings }
            }
            // Checks a new handle half a second after the player stops typing.
            .task(id: handle) {
                availability = nil
                saveError = nil
                guard handleChanged, !handle.isEmpty, HandleRules.isValid(handle) else { return }
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                let result = await HandleService.availability(of: handle)
                if !Task.isCancelled { availability = result }
            }
        }
    }

    /// Reserves a changed handle (or frees the old one if cleared), then saves and closes.
    private func saveAndClose() {
        let player = viewModel.player
        guard handleChanged else { dismiss(); return }
        isSaving = true
        saveError = nil
        Task {
            do {
                if handle.isEmpty {
                    await HandleService.releaseAll()
                    player.settings.handle = ""
                    // Nobody is left without a unique handle: reserve one from the email.
                    await HandleService.ensureHandle(for: player)
                } else {
                    try await HandleService.claim(handle)
                    player.settings.handle = HandleRules.normalized(handle)
                }
                dismiss()
            } catch {
                availability = .taken
                saveError = error.localizedDescription
            }
            isSaving = false
        }
    }
}

#Preview {
    NavigationStack { ProfileView() }
        .previewEnvironment()
}
