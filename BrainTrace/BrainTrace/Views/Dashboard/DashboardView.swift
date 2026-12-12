//
//  DashboardView.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 05/12/2026.
//

import SwiftUI

struct DashboardView: View {
    @Binding var selectedTab: AppTab
    @State private var viewModel = DashboardViewModel()
    @State private var showInbox = false
    @State private var showStreak = false
    @State private var showMenu = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    greetingSection
                    profileRow
                    QuickPlayCard { selectedTab = .play }
                    circleSection
                    upNextSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(
                LinearGradient(
                    colors: [Color.btMint.opacity(0.7), Color.btBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showMenu = true } label: {
                        Image(systemName: "brain.head.profile")
                            .foregroundStyle(Color.btPrimary)
                    }
                    .accessibilityLabel("App menu")
                }
                ToolbarItem(placement: .principal) {
                    Text("Brain Trace").font(.subheadline.weight(.semibold))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Inbox") { showInbox = true }
                        .font(.subheadline)
                        .foregroundStyle(Color.btPrimary)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showInbox) { PlaceholderSheet(title: "Inbox") }
            .sheet(isPresented: $showStreak) {
                PlaceholderSheet(title: "\(viewModel.user.streakDays)-day streak")
            }
            .sheet(isPresented: $showMenu) { PlaceholderSheet(title: "Menu") }
        }
    }

    // MARK: Sections

    private var greetingSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(viewModel.greeting), \(viewModel.firstName)")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Color.btTextDark)
            Text("A little curiosity goes a long way.")
                .font(.subheadline)
                .foregroundStyle(Color.btTextMuted)
        }
        .padding(.top, 8)
    }

    private var profileRow: some View {
        HStack(spacing: 10) {
            Button { selectedTab = .profile } label: {
                HStack(spacing: 10) {
                    Text(viewModel.user.initials)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                        .frame(width: 36, height: 36)
                        .background(Color.btMint, in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text(viewModel.user.handle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.btTextDark)
                        Text("Level \(viewModel.user.level) · \(viewModel.user.title)")
                            .font(.caption)
                            .foregroundStyle(Color.btTextMuted)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open profile")

            Spacer()

            Button { showStreak = true } label: {
                Text("\(viewModel.user.streakDays)-day streak")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btStreakText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.btStreakBG, in: Capsule())
            }
        }
    }

    private var circleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Or bring your own circle")
                .font(.headline)
                .foregroundStyle(Color.btTextDark)
            HStack(spacing: 10) {
                CircleActionButton(title: "Create room") {
                    // TODO: open Create Room screen (Feature 3)
                    selectedTab = .play
                }
                CircleActionButton(title: "Join room") {
                    // TODO: open Join Room screen (Feature 3)
                    selectedTab = .play
                }
            }
        }
    }

    private var upNextSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Up next", trailing: "Tournaments →") {
                selectedTab = .tournaments
            }
            TournamentRow(tournament: viewModel.nextTournament) {
                selectedTab = .tournaments
            }
        }
    }
}

// MARK: - Placeholder for screens owned by other features
struct PlaceholderSheet: View {
    let title: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Text("\(title) – coming soon")
                .foregroundStyle(Color.btTextMuted)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    DashboardView(selectedTab: .constant(.home))
}
