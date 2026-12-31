//
//  RankingsView.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import SwiftUI

struct RankingsView: View {
    @Bindable var viewModel: ProfileViewModel
    @State private var showPeriodSheet = false
    // Friends (added by handle)
    @State private var friendStore = FriendStore.shared
    @State private var friendHandle = ""
    @State private var friendError: String?
    @State private var friendMessage: String?
    @State private var isAddingFriend = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Curiosity has company")
                        .btFont(size: 30, weight: .bold)
                        .foregroundStyle(Color.btTextDark)
                    Text(viewModel.seasonLine)
                        .font(.subheadline)
                        .foregroundStyle(Color.btTextMuted)
                }
                .padding(.top, 8)

                filterChips
                highlightCard
                if viewModel.audience == .friends {
                    ForEach(friendStore.incoming) { request in
                        FriendRequestRow(name: "\(request.fromHandle) wants to be friends",
                                         onAccept: { friendStore.accept(request) },
                                         onDecline: { friendStore.delete(request) })
                    }
                    addFriendCard
                }
                leaderboardList

                Text(viewModel.footnote)
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)

                if viewModel.audience == .friends {
                    ShareLink(item: "Join me on Brain Trace! Add \(viewModel.profile.handle) to compete.") {
                        Text("Invite friends")
                    }
                    .buttonStyle(BTSecondaryButtonStyle())
                }
            }
            .btReadableWidth()
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .btScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.subheadline.weight(.semibold))
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Rules") { RankingRulesView() }
                    .font(.subheadline)
            }
        }
        .sheet(isPresented: $showPeriodSheet) {
            PeriodPickerSheet(selected: $viewModel.period, audience: viewModel.audience)
        }
        // Online rankings: send your latest points, then follow everyone's.
        .task {
            LeaderboardService.publish()
            LeaderboardFeed.shared.startListening()
            friendStore.startListening()
        }
    }

    // MARK: Pieces

    /// Ask a player by handle, see who hasn't answered yet, and remove friends.
    private var addFriendCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add a friend")
                .font(.headline)
                .foregroundStyle(Color.btTextDark)
            HStack(spacing: 8) {
                TextField("@handle", text: $friendHandle)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(addFriend)
                    .padding(12)
                    .background(Color.btSurface, in: Capsule())
                    .overlay(Capsule().stroke(Color.btHairline, lineWidth: 1))
                    .onChange(of: friendHandle) {
                        friendError = nil
                        if !friendHandle.isEmpty { friendMessage = nil }
                    }
                Button(action: addFriend) {
                    if isAddingFriend { ProgressView() } else { Text("Ask") }
                }
                .buttonStyle(BTSmallButtonStyle(kind: .primary))
                .disabled(friendHandle.trimmingCharacters(in: .whitespaces).isEmpty || isAddingFriend)
            }
            if let friendError {
                Text(friendError)
                    .font(.caption)
                    .foregroundStyle(Color.btDanger)
            }
            Text(friendMessage ?? "They get a request and become your friend once they accept.")
                .font(.caption)
                .foregroundStyle(friendMessage == nil ? Color.btTextMuted : Color.btPrimary)
            ForEach(friendStore.sent) { request in
                HStack {
                    PlayerProfileButton(uid: request.to, name: request.toHandle) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(request.toHandle)
                                .font(.subheadline)
                                .foregroundStyle(Color.btTextDark)
                            Text("Waiting for them to accept")
                                .font(.caption)
                                .foregroundStyle(Color.btTextMuted)
                        }
                    }
                    Spacer()
                    Button("Cancel") { friendStore.delete(request) }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                        .accessibilityLabel("Cancel request to \(request.toHandle)")
                }
            }
            ForEach(friendStore.friends) { friend in
                HStack {
                    PlayerProfileButton(uid: friend.id, name: friend.handle) {
                        Text(friend.handle)
                            .font(.subheadline)
                            .foregroundStyle(Color.btTextDark)
                    }
                    Spacer()
                    Button("Remove") { friendStore.remove(friend) }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                        .accessibilityLabel("Remove \(friend.handle)")
                }
            }
        }
        .btCard()
    }

    private func addFriend() {
        let typed = friendHandle.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty else { return }
        isAddingFriend = true
        friendError = nil
        Task {
            do {
                let isFriend = try await friendStore.add(handle: typed)
                friendHandle = ""
                friendMessage = isFriend ? "They had already asked you, so you're friends now."
                    : "Request sent to \(HandleRules.normalized(typed))."
            } catch {
                friendError = error.localizedDescription
            }
            isAddingFriend = false
        }
    }

    private var filterChips: some View {
        HStack(spacing: 8) {
            ForEach(RankingAudience.allCases) { audience in
                Button { viewModel.audience = audience } label: {
                    Text(audience == .friends && !friendStore.incoming.isEmpty
                         ? "Friends · \(friendStore.incoming.count) new" : audience.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(viewModel.audience == audience ? Color.btOnPrimary : Color.btPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(viewModel.audience == audience ? Color.btPrimary : Color.btMint,
                                    in: Capsule())
                }
            }
            Spacer()
            Button { showPeriodSheet = true } label: {
                Label(viewModel.period.shortName, systemImage: "calendar")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.btMint, in: Capsule())
            }
            .accessibilityLabel("Period: \(viewModel.period.shortName)")
        }
    }

    private var highlightCard: some View {
        HStack(spacing: 12) {
            Image(systemName: viewModel.audience == .global ? "list.number" : "person.2")
                .foregroundStyle(Color.btPrimary)
                .frame(width: 40, height: 40)
                .background(Color.btMint, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.highlightTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                Text(viewModel.highlightDetail)
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
            }
            Spacer()
        }
        .btCard()
    }

    private var leaderboardList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(viewModel.listTitle)
                    .font(.headline)
                    .foregroundStyle(Color.btTextDark)
                Spacer()
                Text(viewModel.audience == .global ? "Season points" : viewModel.period.shortName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
            VStack(spacing: 0) {
                let entries = viewModel.rankedLeaderboard
                if entries.isEmpty {
                    Text("No one here yet.")
                        .font(.subheadline)
                        .foregroundStyle(Color.btTextMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                }
                ForEach(entries) { ranked in
                    PlayerProfileButton(uid: ranked.entry.uid, name: ranked.entry.name) {
                        LeaderboardRow(ranked: ranked)
                    }
                    if ranked.id != entries.last?.id { Divider() }
                }
            }
            .btCard()
        }
    }
}

// MARK: - Period filter sheet (Figma screen 07)
struct PeriodPickerSheet: View {
    @Binding var selected: RankingPeriod
    let audience: RankingAudience
    @State private var pending: RankingPeriod = .thisMonth
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Choose a period").font(.headline)
                Spacer()
                Button("Close") { dismiss() }
                    .font(.subheadline)
                    .foregroundStyle(Color.btPrimary)
            }
            Text("Audience stays \(audience.rawValue). Choose which points to show.")
                .font(.caption)
                .foregroundStyle(Color.btTextMuted)

            ForEach(RankingPeriod.allCases) { period in
                Button { pending = period } label: {
                    HStack {
                        if pending == period {
                            Image(systemName: "checkmark").foregroundStyle(Color.btPrimary)
                        }
                        Text(period.title)
                            .font(.subheadline)
                            .foregroundStyle(Color.btTextDark)
                        Spacer()
                    }
                    .padding(14)
                    .background(pending == period ? Color.btMint : Color.btSurface,
                                in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(pending == period ? Color.btPrimary : Color.btTextMuted.opacity(0.3))
                    )
                }
            }

            HStack(spacing: 10) {
                Button("Cancel") { dismiss() }
                    .buttonStyle(BTSecondaryButtonStyle())
                Button("Apply \(pending.shortName)") {
                    selected = pending
                    dismiss()
                }
                .buttonStyle(BTPrimaryButtonStyle())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
        }
        .padding(20)
        .onAppear { pending = selected }
        .presentationDetents([.medium])
    }
}
