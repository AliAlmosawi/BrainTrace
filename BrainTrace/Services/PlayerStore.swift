//
//  PlayerStore.swift
//  BrainTrace
//
//  The signed-in player's own data: what they chose during setup (name, handle,
//  interests, difficulty limits) and every match they have actually finished.
//
//  Nothing here is pre-filled. A new account starts with no matches, level 1 and
//  no streak; every number on Home, Profile, Rankings and Achievements is worked
//  out from `matches` by ProgressCalculator (Mujtaba, Feature 10).
//
//  Saved on this device per Firebase account (uid), so two accounts on the same
//  phone never see each other's progress. Next step: move to Firestore
//  (users/{uid} and users/{uid}/matches) so progress follows the account.
//

import Foundation
import Observation

/// What the player chose in profile setup or Edit profile.
struct PlayerSettings: Codable, Equatable {
    var displayName = ""
    var handle = ""
    var interests: [String] = []
    var startingLevel = 1
    var ceilingLevel = 4
    /// nil until the player picks one (initials are shown meanwhile).
    var avatar: AvatarStyle? = nil
}

@Observable
final class PlayerStore {
    /// One store for the running app. Also put in the environment by BrainTraceApp.
    static let shared = PlayerStore()

    private(set) var userID: String?
    private(set) var email: String?
    private(set) var matches: [MatchRecord] = []

    var settings = PlayerSettings() {
        didSet { if settings != oldValue { save() } }
    }

    @ObservationIgnored private var isLoading = false

    private init() {}

    // MARK: Account

    /// Called whenever the Firebase account changes (sign in, sign up, sign out).
    func switchUser(id: String?, email: String?) {
        self.email = email
        guard id != userID else { return }
        userID = id
        load()
    }

    /// Adds a finished match. Ignored when nobody is signed in.
    func record(_ match: MatchRecord) {
        guard userID != nil else { return }
        matches.append(match)
        save()
        LeaderboardService.publish(self)   // keep the online rankings up to date (Feature 11)
    }

    // MARK: What screens show

    var displayName: String {
        let typed = settings.displayName.trimmingCharacters(in: .whitespaces)
        if !typed.isEmpty { return typed }
        return Self.name(fromEmail: email) ?? "New player"
    }

    var handle: String {
        let typed = settings.handle.trimmingCharacters(in: .whitespaces)
        if !typed.isEmpty { return typed.hasPrefix("@") ? typed : "@" + typed }
        guard let local = email?.split(separator: "@").first else { return "" }
        return "@" + local.lowercased()
    }

    var firstName: String {
        displayName.split(separator: " ").first.map(String.init) ?? displayName
    }

    var initials: String { Self.initials(of: displayName) }

    var interestsText: String {
        settings.interests.isEmpty ? "No interests chosen yet" : settings.interests.joined(separator: " · ")
    }

    var experience: Int { ProgressCalculator.experience(from: matches) }
    var level: Int { ProgressCalculator.level(forExperience: experience) }
    var levelTitle: String { ProgressCalculator.levelTitle(for: level) }
    var streak: Int { ProgressCalculator.currentStreak(in: matches) }
    var accuracyPercent: Int {
        Int((ProgressCalculator.overallAccuracy(of: matches) * 100).rounded())
    }
    var achievements: [Achievement] { ProgressCalculator.achievements(from: matches) }
    var unlockedAchievements: [Achievement] { achievements.filter(\.isUnlocked) }

    /// Season points: XP from ranked matches only (practice is always unranked).
    func seasonPoints(from start: Date?, to end: Date? = nil) -> Int {
        Self.seasonPoints(in: matches, from: start, to: end)
    }

    static func seasonPoints(in records: [MatchRecord], from start: Date?, to end: Date? = nil) -> Int {
        records
            .filter { $0.mode != .botPractice }
            .filter { record in start.map { record.date >= $0 } ?? true }
            .filter { record in end.map { record.date < $0 } ?? true }
            .reduce(0) { $0 + ProgressCalculator.experience(for: $1) }
    }

    // MARK: Other accounts on this device (for rankings)

    struct SavedPlayer: Identifiable {
        let id: String          // Firebase uid
        let displayName: String
        let handle: String
        let matches: [MatchRecord]
    }

    /// Every account that has used the app on this phone, with its real matches.
    static func savedPlayers() -> [SavedPlayer] {
        let defaults = UserDefaults.standard
        return defaults.dictionaryRepresentation().keys
            .filter { $0.hasPrefix(keyPrefix) }
            .compactMap { key -> SavedPlayer? in
                guard let data = defaults.data(forKey: key),
                      let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return nil }
                let uid = String(key.dropFirst(keyPrefix.count))
                let shownName = snapshot.settings.displayName.isEmpty
                    ? (Self.name(fromEmail: snapshot.email) ?? "Player") : snapshot.settings.displayName
                return SavedPlayer(id: uid, displayName: shownName,
                                   handle: snapshot.settings.handle, matches: snapshot.matches)
            }
    }

    // MARK: Saving on the phone

    private static let keyPrefix = "braintrace.player."

    private struct Snapshot: Codable {
        var email: String?
        var settings: PlayerSettings
        var matches: [MatchRecord]
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }

        settings = PlayerSettings()
        matches = []
        guard let userID,
              let data = UserDefaults.standard.data(forKey: Self.keyPrefix + userID),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        settings = snapshot.settings
        // Older saves allowed level 5; the game only has levels 1–4.
        settings.ceilingLevel = min(max(settings.ceilingLevel, 1), 4)
        settings.startingLevel = min(max(settings.startingLevel, 1), settings.ceilingLevel)
        matches = snapshot.matches
    }

    private func save() {
        guard !isLoading, let userID else { return }
        let snapshot = Snapshot(email: email, settings: settings, matches: matches)
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.keyPrefix + userID)
        }
    }

    // MARK: Helpers

    /// "ari.kim@example.com" → "Ari"
    static func name(fromEmail email: String?) -> String? {
        guard let local = email?.split(separator: "@").first,
              let first = local.split(whereSeparator: { ".-_+".contains($0) }).first else { return nil }
        let name = String(first.prefix(while: { $0.isLetter }))
        return name.count >= 2 ? name.capitalized : nil
    }

    static func initials(of name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}
