//
//  TermsView.swift
//  BrainTrace
//
//  Feature 1 · Log In, Sign Up & Account Setup (Sayed Ali).
//  The Terms of Service, opened from the blue link on the sign-up screen.
//  Keep it true to what the app really does when a feature changes.
//

import SwiftUI

struct TermsView: View {
    @Environment(\.dismiss) private var dismiss

    private let sections: [(title: String, text: String)] = [
        ("Your account",
         "Use an email address you can open, because password resets are sent there. Keep your password to yourself. You're responsible for what happens on your account."),
        ("Play fair",
         "Don't cheat, don't use more than one account to collect points, and don't try to break or misuse the app. Rankings are for fun: points and badges have no money value."),
        ("Be kind",
         "Your name, handle, quizzes and reports must not be offensive, hateful or unsafe, and must not pretend to be someone else. Don't put private information in them."),
        ("Quizzes you write",
         "Your quizzes stay yours. By sending one for review, you let our admins read and correct it, and let the players in your room play it. Only share questions you're allowed to share."),
        ("AI questions and hints",
         "Some questions and hints are written by Google's AI, and they can be wrong. Topics you type and questions you ask a hint for are sent to it, so don't type personal information there."),
        ("Suspensions",
         "An admin can suspend an account that breaks these rules. If you think it was a mistake, you can send the admins one message from the suspension screen."),
        ("What we save",
         "We save your email, name, handle, avatar, interests, match results, badges, friends, quizzes and reports with Google Firebase, so your progress follows your account. Your password is handled by Firebase and our team can't see it."),
        ("What others see",
         "Other players can see your name, handle, avatar and points in rooms, tournaments and rankings. Your public profile also shows your level, streak, number of matches, accuracy and badges. They can't see your email. If you don't choose a handle, one is made from the first part of your email address."),
        ("Changes",
         "Brain Trace is a student project, so features can change, stop working or be removed. We may also update these terms.")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Please read these before you create an account.")
                        .foregroundStyle(Color.btMuted)
                    ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(index + 1). \(section.title)")
                                .font(.headline)
                                .foregroundStyle(Color.btInk)
                                .accessibilityAddTraits(.isHeader)
                            Text(section.text)
                                .font(.subheadline)
                                .foregroundStyle(Color.btInk)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .btReadableWidth()
                .padding(20)
            }
            .background(BrainTraceBackground())
            .navigationTitle("Terms of Service")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    TermsView()
}
