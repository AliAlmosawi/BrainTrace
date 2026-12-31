//
//  NewBadgeSheet.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Integration: the "New badge unlocked" message after any finished match
//  (quiz room, bot practice, tournament), not only after a tie-breaker.
//  PlayerStore.record works out which badges a match unlocked; each match
//  screen adds `.announcesNewBadges()` to show them.
//

import SwiftUI

extension View {
    /// Shows the "New badge unlocked" sheet when the latest match unlocked badges.
    /// `isFallback`: for the tabs, which only announce when no match screen is open.
    func announcesNewBadges(isFallback: Bool = false) -> some View {
        modifier(NewBadgeAnnouncer(isFallback: isFallback))
    }
}

/// The open screens that can announce badges. Only the one on top does.
@Observable
private final class BadgeScreens {
    static let shared = BadgeScreens()
    var open: [UUID] = []
}

/// The badges to show. Copied out of PlayerStore so the sheet keeps them while it closes.
private struct BadgeAnnouncement: Identifiable {
    let id = UUID()
    let badges: [Achievement]
}

private struct NewBadgeAnnouncer: ViewModifier {
    let isFallback: Bool
    @State private var announcement: BadgeAnnouncement?
    @State private var id = UUID()

    private var isOnTop: Bool {
        isFallback ? BadgeScreens.shared.open.isEmpty : BadgeScreens.shared.open.last == id
    }
    /// The badges this screen should announce now.
    private var waiting: [Achievement] { isOnTop ? PlayerStore.shared.newBadges : [] }

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !isFallback, !BadgeScreens.shared.open.contains(id) else { return }
                BadgeScreens.shared.open.append(id)
            }
            .onDisappear { BadgeScreens.shared.open.removeAll { $0 == id } }
            .task(id: waiting) {
                guard !waiting.isEmpty else { return }
                // Back on the tabs: let the match screen finish closing first.
                if isFallback { try? await Task.sleep(for: .seconds(1)) }
                guard !Task.isCancelled, !waiting.isEmpty else { return }
                announcement = BadgeAnnouncement(badges: waiting)
                PlayerStore.shared.clearNewBadges()
            }
            .sheet(item: $announcement) { announcement in
                NewBadgeSheet(badges: announcement.badges)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
    }
}

/// Same layout as the Tie Breaker's badge sheet (Figma 14 · 03).
struct NewBadgeSheet: View {
    let badges: [Achievement]

    @State private var showcaseMessage: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ForEach(badges) { badge in
                    VStack(spacing: 10) {
                        Image(systemName: badge.iconName)
                            .font(.largeTitle)
                            .foregroundStyle(AchievementTheme.teal)
                            .frame(width: 80, height: 80)
                            .background(AchievementTheme.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 20))
                            .accessibilityHidden(true)
                        Text("NEW BADGE UNLOCKED")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AchievementTheme.accent)
                        Text(badge.title)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color.btInk)
                            .multilineTextAlignment(.center)
                        Text(badge.detail)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.btMuted)
                            .multilineTextAlignment(.center)
                        tbPrimaryButton("Add to badge showcase") { pin(badge) }
                    }
                }

                if let showcaseMessage {
                    Text(showcaseMessage)
                        .font(.footnote)
                        .foregroundStyle(AchievementTheme.accent)
                }
                tbSecondaryButton("Done") { dismiss() }
            }
            .btReadableWidth()
            .padding(20)
        }
        .background(BrainTraceBackground())
        .confetti(trigger: true)                 // A6
        .onAppear { GameEffects.celebrate() }
    }

    private func pin(_ badge: Achievement) {
        showcaseMessage = ShowcaseStorage.pin(badge.id)
            ? "Added to your badge showcase."
            : "Your showcase is full. Unpin a badge in Achievements to make room."
    }
}

#Preview {
    NewBadgeSheet(badges: [Achievement(id: "sample", title: "Sharp Thinker",
                                       detail: "Get 70% right in 5 Hard or Expert Logic matches",
                                       iconName: "brain.head.profile", target: 5, progress: 5)])
}
