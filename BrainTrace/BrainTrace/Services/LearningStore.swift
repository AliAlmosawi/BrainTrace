//
//  LearningStore.swift
//  BrainTrace
//
//  Feature 7 · Adaptive Difficulty (Ali Hubail): what the app has learned about the
//  signed-in player, so practice picks up where they left off.
//
//    • A skill score (0–100) for each subject. AdaptiveDifficultyEngine moves it after
//      every practice answer and turns it into a level (Easy / Medium / Hard / Expert).
//    • A memory of practice questions (spaced repetition): a missed question comes
//      back two rounds later; one answered right steps aside so new ones come first.
//
//  Saved on this phone per account, like FriendStore, and copied to the cloud by
//  Cloud Progress Sync (A4) so it follows the account to other phones.
//  Plain maths only: no AI is involved here.
//

import Foundation
import Observation

/// The player's skill in one subject.
struct SubjectSkill: Codable, Equatable {
    var rating: Double          // 0–100
    var answers = 0             // practice answers counted so far (new players move faster)
}

/// What happened the times a practice question was asked.
struct QuestionMemory: Codable, Equatable {
    var right = 0
    var wrong = 0
    var lastRound = 0           // the practice round it was last asked in
    var dueRound: Int?          // a missed question comes back in this round

    /// Answered right and not waiting for a review.
    var isKnown: Bool { right > 0 && dueRound == nil }
}

struct LearningProfile: Codable, Equatable {
    var skills: [String: SubjectSkill] = [:]        // QuizSubject.rawValue → skill
    var memory: [String: QuestionMemory] = [:]      // QuestionKey → memory
    var rounds = 0                                  // practice rounds started
}

@Observable
final class LearningStore {
    static let shared = LearningStore()

    /// How many rounds later a missed question comes back.
    static let reviewGap = 2

    private(set) var profile = LearningProfile()
    /// A4: when the profile last changed (the newest copy wins between phones).
    @ObservationIgnored private(set) var savedAt: Date?
    @ObservationIgnored private var userID: String?
    private static let keyPrefix = "braintrace.learning."

    private init() {}

    // MARK: Account

    /// Called whenever the Firebase account changes (from RootView).
    func switchUser(id: String?) {
        guard id != userID else { return }
        userID = id
        profile = LearningProfile()
        savedAt = nil
        guard let id, let data = UserDefaults.standard.data(forKey: Self.keyPrefix + id),
              let saved = try? JSONDecoder().decode(LearningProfile.self, from: data) else { return }
        profile = saved
        savedAt = UserDefaults.standard.object(forKey: Self.keyPrefix + id + ".savedAt") as? Date
    }

    /// A4: a newer copy arrived from another phone.
    func applyCloud(_ cloudProfile: LearningProfile, savedAt cloudSavedAt: Date?) {
        profile = cloudProfile
        savedAt = cloudSavedAt
        saveOnPhone()
    }

    // MARK: Skills

    func skill(for subject: QuizSubject) -> SubjectSkill? {
        profile.skills[subject.rawValue]
    }

    func setSkill(_ skill: SubjectSkill, for subject: QuizSubject) {
        profile.skills[subject.rawValue] = skill
        save()
    }

    // MARK: Question memory (spaced repetition)

    /// A practice round is starting. Returns its number.
    @discardableResult
    func startRound() -> Int {
        profile.rounds += 1
        save()
        return profile.rounds
    }

    func memory(for key: String) -> QuestionMemory? {
        profile.memory[key]
    }

    /// Records one answer. A miss is scheduled to come back; getting a review right clears it.
    func remember(_ key: String, correct: Bool) {
        var item = profile.memory[key] ?? QuestionMemory()
        item.lastRound = profile.rounds
        if correct {
            item.right += 1
            item.dueRound = nil
        } else {
            item.wrong += 1
            item.dueRound = profile.rounds + Self.reviewGap
        }
        profile.memory[key] = item
        save()
    }

    /// A missed question whose review round has come.
    func isDue(_ key: String) -> Bool {
        guard let due = profile.memory[key]?.dueRound else { return false }
        return due <= profile.rounds
    }

    // MARK: Saving

    private func save() {
        savedAt = Date()
        saveOnPhone()
        PlayerStore.shared.cloudDataChanged()
    }

    private func saveOnPhone() {
        guard let userID, let data = try? JSONEncoder().encode(profile) else { return }
        UserDefaults.standard.set(data, forKey: Self.keyPrefix + userID)
        UserDefaults.standard.set(savedAt, forKey: Self.keyPrefix + userID + ".savedAt")
    }
}
