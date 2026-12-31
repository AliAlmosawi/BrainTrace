//
//  StudyReminders.swift
//  BrainTrace
//
//  Additional feature A5 · Study Reminders (Sayed Ali).
//  Local notifications at a time the player picks. Nothing is sent from a server:
//  the phone plans the next week of reminders from the player's own progress and
//  plans them again whenever a match is saved or the app opens.
//
//  • Played today: no reminder today.
//  • Streak still alive but not played today: "Your 4-day streak ends tonight."
//  • Otherwise: a nudge towards the weakest subject.
//  Settings are kept per account on this phone (reminders belong to the device).
//

import Foundation
import Observation
import UserNotifications

/// One planned reminder.
struct PlannedReminder: Equatable {
    let date: Date
    let title: String
    let body: String
}

@Observable
final class StudyReminders {
    static let shared = StudyReminders()

    /// How many days ahead are planned. Rebuilt every time the app opens or a match is saved.
    static let daysAhead = 7
    private static let idPrefix = "braintrace.reminder."

    private(set) var isEnabled = false
    /// Hour and minute of the daily reminder (default 7:00 PM).
    private(set) var hour = 19
    private(set) var minute = 0
    /// The person turned notifications off for Brain Trace in iOS Settings.
    private(set) var isBlockedInSettings = false

    @ObservationIgnored private var userID: String?
    /// Goes up with every plan, so an older one still being made stops.
    @ObservationIgnored private var planNumber = 0
    private var storageKey: String? { userID.map { "braintrace.reminders." + $0 } }

    private init() {}

    // MARK: Account

    /// Loads this account's choice and re-plans. Signed out: no reminders at all.
    func switchUser(id: String?) {
        userID = id
        load()
        Task { await reschedule() }
    }

    // MARK: Changing the settings

    /// Turning on asks iOS for permission the first time.
    func setEnabled(_ enabled: Bool) async {
        if enabled {
            let center = UNUserNotificationCenter.current()
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            isBlockedInSettings = !granted
            isEnabled = granted
        } else {
            isEnabled = false
        }
        save()
        await reschedule()
    }

    func setTime(hour: Int, minute: Int) async {
        self.hour = hour
        self.minute = minute
        save()
        await reschedule()
    }

    /// The reminder time as a Date today (for the time picker).
    var timeToday: Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    /// What the next reminder will say, for the settings screen.
    var nextReminder: PlannedReminder? {
        guard isEnabled else { return nil }
        return Self.plan(matches: PlayerStore.shared.matches, hour: hour, minute: minute).first
    }

    // MARK: Planning

    /// Replaces the planned notifications with a fresh week based on the latest progress.
    func reschedule() async {
        planNumber += 1
        let thisPlan = planNumber
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers:
            pending.map(\.identifier).filter { $0.hasPrefix(Self.idPrefix) })

        guard isEnabled, userID != nil else { return }
        let status = await center.notificationSettings().authorizationStatus
        isBlockedInSettings = status == .denied
        guard status == .authorized || status == .provisional else { return }

        let calendar = Calendar.current
        for (index, reminder) in Self.plan(matches: PlayerStore.shared.matches,
                                           hour: hour, minute: minute).enumerated() {
            guard thisPlan == planNumber else { return }      // turned off, or planned again
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: Self.idPrefix + String(index),
                                                        content: content, trigger: trigger))
        }
    }

    /// The reminders for the next `daysAhead` days, assuming the player doesn't play
    /// in between (if they do, the plan is rebuilt). Pure, so it can be tested.
    static func plan(matches: [MatchRecord], hour: Int, minute: Int,
                     now: Date = Date(), calendar: Calendar = .current) -> [PlannedReminder] {
        let today = calendar.startOfDay(for: now)
        let playedToday = matches.contains { calendar.isDate($0.date, inSameDayAs: now) }
        let streak = ProgressCalculator.currentStreak(in: matches, now: now)
        let weakest = weakestSubject(in: matches)

        var reminders: [PlannedReminder] = []
        for offset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  date > now else { continue }
            if offset == 0 && playedToday { continue }      // already practised today

            // Is the streak still alive on that day if nothing else is played?
            // Played today: it lasts until tomorrow night. Not today: only tonight.
            let streakEndsThatNight = streak > 0 && offset == (playedToday ? 1 : 0)
            if streakEndsThatNight {
                reminders.append(PlannedReminder(
                    date: date,
                    title: "Your \(streak)-day streak ends tonight",
                    body: "One quick round keeps it going."))
            } else if let weakest {
                reminders.append(PlannedReminder(
                    date: date,
                    title: "Time for a quick round",
                    body: "\(weakest.rawValue) is your weakest subject. A round there helps most."))
            } else {
                reminders.append(PlannedReminder(
                    date: date,
                    title: "Time for a quick round",
                    body: "Five minutes of practice keeps your brain sharp."))
            }
        }
        return reminders
    }

    /// The played subject with the lowest mastery, or nil before the first match.
    static func weakestSubject(in matches: [MatchRecord]) -> QuizSubject? {
        let played = Set(matches.filter { $0.customSubject == nil }.map(\.subject))
        guard !played.isEmpty else { return nil }
        let scores = ProgressCalculator.masteryScores(in: matches)
        return QuizSubject.allCases
            .filter { played.contains($0) }
            .min { (scores[$0] ?? 0) < (scores[$1] ?? 0) }
    }

    // MARK: Saving on the phone

    private struct Saved: Codable {
        var isEnabled: Bool
        var hour: Int
        var minute: Int
    }

    private func load() {
        isEnabled = false
        hour = 19
        minute = 0
        guard let storageKey,
              let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        isEnabled = saved.isEnabled
        hour = saved.hour
        minute = saved.minute
    }

    private func save() {
        guard let storageKey,
              let data = try? JSONEncoder().encode(Saved(isEnabled: isEnabled, hour: hour, minute: minute)) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
