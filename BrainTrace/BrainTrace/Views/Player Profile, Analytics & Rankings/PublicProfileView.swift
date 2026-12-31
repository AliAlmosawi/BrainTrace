//
//  PublicProfileView.swift
//  BrainTrace
//
//  Feature 11 · Player Profile, Analytics & Rankings (Huzaifa)
//  What other players see of someone: handle, avatar, level, streak and badges.
//  Never their email or real name. The data comes from their row in the online rankings.
//

import SwiftUI

/// Makes a player's name or row open their public profile.
struct PlayerProfileButton<Label: View>: View {
    let uid: String
    let name: String
    @ViewBuilder let label: () -> Label

    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: { label().contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityHint("Opens their profile")
            .sheet(isPresented: $isOpen) { PublicProfileView(uid: uid, name: name) }
    }
}

struct PublicProfileView: View {
    let uid: String
    /// Shown while loading, and when they have no public profile yet.
    let name: String

    @Environment(\.dismiss) private var dismiss
    @State private var feed = LeaderboardFeed.shared
    @State private var gaveUp = false

    private var standing: RemoteStanding? { feed.standings.first { $0.id == uid } }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if let standing {
                        PublicProfileContent(standing: standing)
                    } else if feed.isLive || gaveUp {
                        VStack(spacing: 10) {
                            Image(systemName: "person.crop.circle.badge.questionmark")
                                .font(.largeTitle)
                                .foregroundStyle(Color.btPrimary)
                            Text(name).font(.headline).foregroundStyle(Color.btInk)
                            Text(feed.isLive ? "This player doesn't have a public profile yet."
                                             : "Can't load this profile. Check your connection and try again.")
                                .font(.subheadline)
                                .foregroundStyle(Color.btMuted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                    }
                }
                .btReadableWidth()
                .padding(20)
            }
            .background(BrainTraceBackground())
            .navigationTitle("Player profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .tint(Color.btPrimary)
        .task {
            feed.startListening()
            FriendStore.shared.startListening()
            try? await Task.sleep(for: .seconds(8))
            gaveUp = true
        }
    }
}

struct PublicProfileContent: View {
    let standing: RemoteStanding

    @State private var friends = FriendStore.shared
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var confirmRemove = false

    private var profile: PublicProfile? { standing.profile }
    private var isMe: Bool { standing.id == PlayerStore.shared.userID }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            if isMe {
                Text("This is what other players see.")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            } else {
                friendSection
            }
            if let profile {
                stats(profile)
                badges(profile.badges)
            } else {
                Text("Their streak and badges appear once they open the newest version of Brain Trace.")
                    .font(.subheadline)
                    .foregroundStyle(Color.btMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .btCard()
            }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            if let avatar = profile?.avatar {
                AvatarView(style: avatar, size: 96)
            } else {
                Text(String(standing.name.drop { $0 == "@" }.prefix(2)).uppercased())
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Color.btPrimary)
                    .frame(width: 96, height: 96)
                    .background(Color.btCardTint, in: Circle())
            }
            Text(standing.name)
                .font(.title2.bold())
                .foregroundStyle(Color.btInk)
            Text((profile.map { "Level \($0.level) · " } ?? "") + standing.levelTitle)
                .font(.subheadline)
                .foregroundStyle(Color.btMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.btTile))
        .accessibilityElement(children: .combine)
    }

    // MARK: Friend button

    @ViewBuilder
    private var friendSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch friends.status(with: standing.id) {
            case .none:
                Button(action: ask) {
                    if isSending { ProgressView().tint(.btActionInk) }
                    else { Label("Send friend request", systemImage: "person.badge.plus") }
                }
                .buttonStyle(BTPrimaryButtonStyle())
                .disabled(isSending)
            case .sent:
                Label("Request sent. Waiting for them to accept.", systemImage: "clock")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btMuted)
                Button("Cancel request") {
                    if let request = friends.sent.first(where: { $0.to == standing.id }) { friends.delete(request) }
                }
                .buttonStyle(BTSecondaryButtonStyle())
            case .received:
                if let request = friends.incoming.first(where: { $0.from == standing.id }) {
                    FriendRequestRow(name: "\(standing.name) wants to be friends",
                                     onAccept: { friends.accept(request) }, onDecline: { friends.delete(request) })
                }
            case .friends:
                HStack {
                    Label("Friends", systemImage: "person.2.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btPrimary)
                    Spacer()
                    Button("Remove") { confirmRemove = true }
                        .font(.subheadline)
                        .foregroundStyle(Color.btDanger)
                }
                .btCard()
            }
            if let errorMessage { BTErrorText(message: errorMessage) }
        }
        .alert("Remove \(standing.name) from your friends?", isPresented: $confirmRemove) {
            Button("Remove", role: .destructive) {
                if let friend = friends.friends.first(where: { $0.id == standing.id }) { friends.remove(friend) }
            }
            Button("Keep", role: .cancel) {}
        }
    }

    private func ask() {
        isSending = true
        errorMessage = nil
        Task {
            do { try await friends.ask(uid: standing.id, handle: standing.name) }
            catch { errorMessage = error.localizedDescription }
            isSending = false
        }
    }

    // MARK: Numbers and badges

    private func stats(_ profile: PublicProfile) -> some View {
        let streak = profile.currentStreak()
        return HStack {
            StatBlock(value: streak == 1 ? "1 day" : "\(streak) days", label: "Streak")
            StatBlock(value: "\(profile.matches)", label: "Matches")
            StatBlock(value: profile.matches > 0 ? "\(profile.accuracy)%" : "–", label: "Accuracy")
        }
        .btCard()
    }

    private func badges(_ badges: [Achievement]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Badges").font(.headline).foregroundStyle(Color.btInk)
                Spacer()
                Text(badges.count == 1 ? "1 badge" : "\(badges.count) badges")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
            }
            if badges.isEmpty {
                Text("No badges yet.")
                    .font(.subheadline)
                    .foregroundStyle(Color.btMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .btCard()
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10, alignment: .top)], spacing: 10) {
                    ForEach(badges) { BadgeTile(badge: $0) }
                }
            }
        }
    }
}

/// Someone asked to be friends: accept or decline.
struct FriendRequestRow: View {
    let name: String
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(name, systemImage: "person.crop.circle.badge.plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btInk)
            HStack(spacing: 10) {
                Button("Accept", action: onAccept).buttonStyle(BTSmallButtonStyle(kind: .primary))
                Button("Decline", action: onDecline).buttonStyle(BTSmallButtonStyle(kind: .secondary))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .btCard()
    }
}

#Preview("Another player") {
    ScrollView {
        PublicProfileContent(standing: RemoteStanding(
            id: "maya", name: "@maya", levelTitle: "Curious Mind", allTime: 1900, monthly: [:],
            profile: PublicProfile(level: 7, streak: 12, lastPlayed: Date(), matches: 48, accuracy: 81, avatar: nil,
                                   badges: Array(Achievement.samples.prefix(7)))))
            .padding(20)
    }
    .background(BrainTraceBackground())
}

#Preview("Friend request") {
    FriendRequestRow(name: "@maya wants to be friends", onAccept: {}, onDecline: {})
        .padding(20)
        .frame(maxHeight: .infinity)
        .background(BrainTraceBackground())
}
