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

struct ProfileView: View {
    @State private var viewModel = ProfileViewModel()
    @State private var showSettings = false
    @State private var showEdit = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Your learning trace")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(Color.btTextDark)
                        .padding(.top, 8)
                    identityCard
                    statsCard
                    badgesSection
                    challengeSection
                    rankingsLink
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .btScreenBackground()
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Brain Trace").font(.subheadline.weight(.semibold))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings") { showSettings = true }
                        .font(.subheadline)
                        .foregroundStyle(Color.btPrimary)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: ProfileRoute.self) { route in
                switch route {
                case .mastery:  MasteryView(viewModel: viewModel)
                case .rankings: RankingsView(viewModel: viewModel)
                }
            }
            .sheet(isPresented: $showSettings) { PlaceholderSheet(title: "Settings") }
            .sheet(isPresented: $showEdit) { EditProfileSheet(viewModel: viewModel) }
        }
    }

    // MARK: Sections

    private var identityCard: some View {
        HStack(spacing: 12) {
            Text(viewModel.profile.initials)
                .font(.headline)
                .foregroundStyle(Color.btPrimary)
                .frame(width: 52, height: 52)
                .background(Color.btMint, in: Circle())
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
                StatBlock(value: "\(viewModel.profile.matches)", label: "Matches")
                StatBlock(value: "\(viewModel.profile.accuracy)%", label: "Accuracy")
                StatBlock(value: "\(viewModel.profile.streakDays) days", label: "Streak")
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
                        Text("4 subjects · Last 30 days")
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
                Text("\(viewModel.badges.count) badges")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
            HStack(spacing: 10) {
                ForEach(viewModel.badges) { BadgeTile(badge: $0) }
            }
        }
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
                    Text("Levels \(viewModel.profile.startingLevel)–\(viewModel.profile.ceilingLevel)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                }
                Slider(value: $viewModel.ceilingSliderValue,
                       in: Double(viewModel.profile.startingLevel)...5, step: 1)
                    .tint(Color.btPrimary)
                    .accessibilityLabel("Challenge ceiling")
                HStack {
                    Text("Foundation"); Spacer(); Text("Advanced")
                }
                .font(.caption2)
                .foregroundStyle(Color.btTextMuted)
                Text("AI stays inside your range. Lower your ceiling anytime.")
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
                Image(systemName: "trophy")
                    .foregroundStyle(Color.btPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.btMint, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Community rankings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btTextDark)
                    Text("#128 · 2,840 season points")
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

    var body: some View {
        NavigationStack {
            Form {
                Section("Identity") {
                    // TODO: avatar picker (Feature 1 owns the avatar picker screen)
                    TextField("Display name", text: $viewModel.profile.displayName)
                    TextField("Handle", text: $viewModel.profile.handle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("Difficulty preferences") {
                    Stepper("Starting level: \(viewModel.profile.startingLevel)",
                            value: $viewModel.profile.startingLevel,
                            in: 1...viewModel.profile.ceilingLevel)
                    Stepper("Challenge ceiling: \(viewModel.profile.ceilingLevel)",
                            value: $viewModel.profile.ceilingLevel,
                            in: viewModel.profile.startingLevel...5)
                }
            }
            .navigationTitle("Edit profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview { ProfileView() }
