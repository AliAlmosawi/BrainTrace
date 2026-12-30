//
//  StudyRemindersView.swift
//  BrainTrace
//
//  Additional feature A5 · Study Reminders (Sayed Ali).
//  Opened from Settings → Learning. Turn the daily reminder on, pick its time,
//  and see what the next reminder will say.
//

import SwiftUI
import UIKit

struct StudyRemindersView: View {
    @Environment(\.openURL) private var openURL
    private var reminders: StudyReminders { StudyReminders.shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    BTEyebrow(text: "STUDY REMINDERS")
                    Text("A nudge at the right time")
                        .font(.largeTitle).bold()
                        .foregroundStyle(Color.btInk)
                    Text("One reminder a day, only on days you haven't played yet.")
                        .foregroundStyle(Color.btMuted)
                }

                BTCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Toggle(isOn: Binding(get: { reminders.isEnabled },
                                             set: { on in Task { await reminders.setEnabled(on) } })) {
                            Text("Daily reminder").bold()
                                .foregroundStyle(Color.btInk)
                        }
                        .tint(Color.btPrimary)

                        if reminders.isEnabled {
                            Divider()
                            DatePicker("Remind me at",
                                       selection: Binding(get: { reminders.timeToday },
                                                          set: { date in
                                                              let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                                                              Task { await reminders.setTime(hour: parts.hour ?? 19,
                                                                                             minute: parts.minute ?? 0) }
                                                          }),
                                       displayedComponents: .hourAndMinute)
                                .foregroundStyle(Color.btInk)
                        }
                    }
                }

                if reminders.isBlockedInSettings {
                    BTCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Notifications are off for Brain Trace", systemImage: "bell.slash")
                                .bold()
                                .foregroundStyle(Color.btInk)
                            Text("Turn them on in iOS Settings to get reminders.")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                    openURL(url)
                                }
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.btPrimary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                if let next = reminders.nextReminder {
                    VStack(alignment: .leading, spacing: 10) {
                        BTSectionTitle(text: "NEXT REMINDER")
                        BTCard {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "bell.badge")
                                    .foregroundStyle(Color.btPrimary)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(next.title).bold()
                                        .foregroundStyle(Color.btInk)
                                    Text(next.body)
                                        .font(.footnote)
                                        .foregroundStyle(Color.btMuted)
                                    Text(next.date.formatted(.dateTime.weekday(.wide).hour().minute()))
                                        .font(.caption)
                                        .foregroundStyle(Color.btMuted)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                        Text("It changes with your progress, for example when your streak is about to end.")
                            .font(.caption)
                            .foregroundStyle(Color.btMuted)
                    }
                }
            }
            .btReadableWidth()
            .padding()
        }
        .background(BrainTraceBackground())
        .navigationBarTitleDisplayMode(.inline)
        .task { await reminders.reschedule() }   // also notices if notifications were turned off
    }
}

#Preview {
    NavigationStack { StudyRemindersView() }
}
