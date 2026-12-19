//
//  NotificationService.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

import UserNotifications

/// Local notifications for tournaments a player has joined.
nonisolated final class NotificationService: @unchecked Sendable {
    static let shared = NotificationService()
    private init() {}

    /// "Lobby is open" and "starting now" alerts. Safe to call again to reschedule.
    func scheduleAlerts(tournamentID: UUID, title: String, lobbyOpensAt: Date, startsAt: Date) {
        cancelAlerts(tournamentID: tournamentID)

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            NotificationService.add(id: "lobby-\(tournamentID.uuidString)",
                                    title: "The lobby is open",
                                    body: "“\(title)” starts in 5 minutes. Get ready!",
                                    at: lobbyOpensAt)
            NotificationService.add(id: "start-\(tournamentID.uuidString)",
                                    title: "Tournament starting",
                                    body: "“\(title)” is starting now.",
                                    at: startsAt)
        }
    }

    func cancelAlerts(tournamentID: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["lobby-\(tournamentID.uuidString)", "start-\(tournamentID.uuidString)"]
        )
    }

    /// Tells the player right away that a tournament they joined was cancelled.
    func notifyCancelled(tournamentID: UUID, title: String) {
        cancelAlerts(tournamentID: tournamentID)

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            NotificationService.add(id: "cancelled-\(tournamentID.uuidString)",
                                    title: "Tournament cancelled",
                                    body: "“\(title)” was cancelled by the organizer. Your place has been released.",
                                    at: Date().addingTimeInterval(2))
        }
    }

    private static func add(id: String, title: String, body: String, at date: Date) {
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }          // already in the past

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}

/// Lets banners appear even while the app is open.
nonisolated final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}
