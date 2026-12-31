//
//  TournamentNotifier.swift
//  BrainTrace
//
//  Local notifications for players who joined a tournament:
//  schedule changes, cancellations and the start.
//

import Foundation
import UserNotifications

enum TournamentNotifier {
    private static let idPrefix = "tournament."
    /// Set on alerts that also show as an in-app pop-up.
    static let hasPopUpKey = "tournamentHasPopUp"

    private static func startID(_ id: UUID) -> String { "\(idPrefix)\(id.uuidString).start" }
    private static func soonID(_ id: UUID) -> String { "\(idPrefix)\(id.uuidString).soon" }
    private static func changeID(_ id: UUID) -> String { "\(idPrefix)\(id.uuidString).change" }

    /// Asked the first time the player joins a tournament.
    static func requestPermission() async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// Compares tournaments before and after an update and tells the player what changed
    /// in the ones they joined.
    static func announceChanges(old: [UUID: Tournament], new: [Tournament],
                                isJoined: (Tournament) -> Bool, me: String?) {
        for t in new where isJoined(t) && !t.removedPlayerIDs.contains(me ?? "") {
            guard let before = old[t.id] else { continue }

            if t.isCancelled, !before.isCancelled {
                post(changeID(t.id), title: "Tournament cancelled",
                     body: "\(t.title) was cancelled by the organiser.")
            } else if t.hasStarted, !before.hasStarted {
                // Same id as the start-time alert, so the player doesn't get two.
                post(startID(t.id), title: "\(t.title) has started",
                     body: "Round 1 is ready. Open Brain Trace to play.")
            } else if !t.isCancelled, !t.hasStarted,
                      before.startsAt != t.startsAt || before.durationMinutes != t.durationMinutes {
                post(changeID(t.id), title: "Schedule changed",
                     body: "\(t.title) now starts \(whenText(t.startsAt)) and lasts \(t.durationMinutes) min.")
            }
        }
    }

    /// Keeps two alerts per joined tournament: when the lobby opens (5 minutes before) and at the start.
    /// These fire even when the app is closed.
    static func scheduleStarts(for tournaments: [Tournament], isJoined: (Tournament) -> Bool, me: String?) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        let pending = await center.pendingNotificationRequests()
            .map(\.identifier).filter { $0.hasPrefix(idPrefix) && ($0.hasSuffix(".start") || $0.hasSuffix(".soon")) }
        center.removePendingNotificationRequests(withIdentifiers: pending)

        guard status == .authorized || status == .provisional else { return }
        let now = Date()
        for t in tournaments where isJoined(t) && !t.isCancelled && !t.hasStarted
            && t.startsAt > now && !t.removedPlayerIDs.contains(me ?? "") {
            if t.lobbyOpensAt > now {
                let soon = UNMutableNotificationContent()
                soon.title = "\(t.title) starts in 5 minutes"
                soon.body = "The lobby is open. Open Brain Trace to get ready."
                soon.sound = .default
                try? await center.add(UNNotificationRequest(identifier: soonID(t.id), content: soon,
                                                            trigger: trigger(at: t.lobbyOpensAt)))
            }
            let content = UNMutableNotificationContent()
            // Planned in advance, so it can't promise the start: it still needs 2 players.
            content.title = "It's time for \(t.title)"
            content.body = "Open Brain Trace to see if it's starting."
            content.sound = .default
            try? await center.add(UNNotificationRequest(identifier: startID(t.id), content: content,
                                                        trigger: trigger(at: t.startsAt)))
        }
    }

    private static func trigger(at date: Date) -> UNCalendarNotificationTrigger {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
    }

    /// Shows a notification right away.
    private static func post(_ id: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        // The in-app pop-up covers these while the app is open (see AppDelegate).
        content.userInfo = [hasPopUpKey: true]
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    /// "today at 6:00 PM", "tomorrow at …", "on Monday, 5 January at …".
    static func whenText(_ date: Date) -> String {
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) { return "today at \(time)" }
        if calendar.isDateInTomorrow(date) { return "tomorrow at \(time)" }
        return "on \(date.formatted(.dateTime.weekday(.wide).day().month(.wide))) at \(time)"
    }
}
