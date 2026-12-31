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
//  phone never see each other's progress, and copied to Firestore by
//  CloudProgressSync (A4) so progress follows the account to any phone.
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
    /// Badges the latest match unlocked, waiting for `announcesNewBadges()` to show them (Feature 10).
    /// Kept on the phone too, so closing the app doesn't lose the message.
    private(set) var newBadges: [Achievement] = [] {
        didSet {
            guard !isLoading, let userID else { return }
            UserDefaults.standard.set(newBadges.map(\.id), forKey: Self.newBadgesKey + userID)
        }
    }
    private static let newBadgesKey = "braintrace.newBadges."

    var settings = PlayerSettings() {
        didSet {
            guard settings != oldValue else { return }
            if !isLoading {
                settingsSavedAt = Date()     // newest edit wins when phones merge
                LeaderboardService.publishSoon()    // others see the new handle and avatar
            }
            save()
        }
    }

    /// A4 · Cloud Progress Sync: what Settings shows about the cloud copy.
    var cloudStatus: CloudSyncStatus = .off {
        didSet {
            if cloudStatus != .syncing { hasCloudAnswer = true }
            if case .synced = cloudStatus { hasSynced = true }
        }
    }
    /// true once the cloud copy has been checked (or can't be) since signing in.
    @ObservationIgnored private var hasCloudAnswer = false
    /// true once this phone really has the account's cloud copy.
    @ObservationIgnored private var hasSynced = false

    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var settingsSavedAt: Date?
    @ObservationIgnored private var cloud: CloudProgressSync?

    private init() {
        cloud = CloudProgressSync(store: self)
    }

    // MARK: Account

    /// Called whenever the Firebase account changes (sign in, sign up, sign out).
    func switchUser(id: String?, email: String?) {
        self.email = email
        guard id != userID else { return }
        userID = id
        load()
        hasCloudAnswer = false
        hasSynced = false
        cloud?.start(userID: id)
    }

    // MARK: Cloud Progress Sync (A4)

    /// This account's progress as shared with its other phones.
    var cloudProgress: CloudProgress {
        CloudProgress(settings: settings,
                      settingsSavedAt: settingsSavedAt,
                      matches: CloudProgress.sorted(matches),
                      showcase: ShowcaseStorage.load(),
                      showcaseSavedAt: ShowcaseStorage.savedAt(),
                      quizzes: QuizStore.shared.quizzes,
                      quizzesSavedAt: QuizStore.shared.savedAt,
                      friends: FriendStore.shared.friends,
                      friendsSavedAt: FriendStore.shared.savedAt,
                      learning: LearningStore.shared.profile,
                      learningSavedAt: LearningStore.shared.savedAt)
    }

    /// Takes in the merged copy after the cloud copy arrived.
    func apply(_ merged: CloudProgress) {
        isLoading = true
        settings = merged.settings
        settingsSavedAt = merged.settingsSavedAt
        matches = merged.matches
        isLoading = false
        if let showcase = merged.showcase, merged.showcaseSavedAt != ShowcaseStorage.savedAt() || showcase != ShowcaseStorage.load() {
            ShowcaseStorage.save(showcase, savedAt: merged.showcaseSavedAt, syncs: false)
        }
        if let quizzes = merged.quizzes, merged.quizzesSavedAt != QuizStore.shared.savedAt || quizzes != QuizStore.shared.quizzes {
            QuizStore.shared.applyCloud(quizzes, savedAt: merged.quizzesSavedAt)
        }
        if let friends = merged.friends, merged.friendsSavedAt != FriendStore.shared.savedAt || friends != FriendStore.shared.friends {
            FriendStore.shared.applyCloud(friends, savedAt: merged.friendsSavedAt)
        }
        if let learning = merged.learning, merged.learningSavedAt != LearningStore.shared.savedAt || learning != LearningStore.shared.profile {
            LearningStore.shared.applyCloud(learning, savedAt: merged.learningSavedAt)
        }
        saveOnPhone()
        LeaderboardService.publish(self)   // points may have changed (Feature 11)
    }

    /// The badge showcase changed (Feature 10).
    func showcaseChanged() {
        cloud?.scheduleUpload()
    }

    /// Quizzes (Feature 12) or friends (Feature 11) changed.
    func cloudDataChanged() {
        cloud?.scheduleUpload()
    }

    /// "Sync now" in Settings: reads the cloud copy again and uploads anything missing.
    func syncNow() {
        cloud?.start(userID: userID)
    }

    /// Waits (up to `timeout`) until the cloud copy has been checked after signing in,
    /// so nothing on a new phone is saved over the account's real settings.
    /// Returns false if the cloud copy couldn't be read.
    @discardableResult
    func waitForCloud(timeout: Duration = .seconds(5)) async -> Bool {
        let deadline = ContinuousClock.now + timeout
        while !hasCloudAnswer && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { break }
        }
        return hasSynced
    }

    /// Adds a finished match. Ignored when nobody is signed in.
    /// Any badges it unlocks are kept in `newBadges` so the screen can announce them.
    /// The Tie Breaker passes `announcesBadges: false` because it shows its own badge sheet.
    func record(_ match: MatchRecord, announcesBadges: Bool = true) {
        guard userID != nil, !matches.contains(where: { $0.id == match.id }) else { return }   // never twice
        let unlockedBefore = Set(unlockedAchievements.map(\.id))
        matches.append(match)
        save()
        LeaderboardService.publish(self)   // keep the online rankings up to date (Feature 11)
        if announcesBadges {
            newBadges += unlockedAchievements.filter { !unlockedBefore.contains($0.id) }
        }
    }

    /// Feature 4: once a tournament has ended, marks it as won if you finished first.
    /// The match was saved with `won: false` when you finished, because the winner
    /// is only known once everyone has played. Uses the tournament's id as the match id.
    /// `place` (1, 2 or 3) gives the tournament's badge.
    func settleTournament(id: UUID, won: Bool, place: Int?, title: String) {
        guard let index = matches.firstIndex(where: { $0.id == id && $0.mode == .tournament }) else { return }
        var match = matches[index]
        if won { match.won = true }
        if let place {
            match.tournamentPlace = place
            match.tournamentTitle = title
        }
        guard match != matches[index] else { return }
        let unlockedBefore = Set(unlockedAchievements.map(\.id))
        matches[index] = match
        save()
        LeaderboardService.publish(self)
        newBadges += unlockedAchievements.filter { !unlockedBefore.contains($0.id) }
    }

    /// Feature 5: the final result of a room you left before everyone had finished.
    /// Corrects the saved match, or adds it if the app was closed before it was saved.
    func settleRoom(_ match: MatchRecord) {
        guard let index = matches.firstIndex(where: { $0.id == match.id }) else {
            record(match)
            return
        }
        let old = matches[index]
        guard match.won, !old.won || old.sharedFirst != match.sharedFirst else { return }
        let unlockedBefore = Set(unlockedAchievements.map(\.id))
        matches[index] = MatchRecord(id: old.id, date: old.date, subject: old.subject, mode: old.mode,
                                     difficultyLevel: old.difficultyLevel,
                                     questionsCorrect: old.questionsCorrect,
                                     questionsTotal: old.questionsTotal,
                                     won: true, sharedFirst: match.sharedFirst, unranked: old.unranked)
        save()
        LeaderboardService.publish(self)
        newBadges += unlockedAchievements.filter { !unlockedBefore.contains($0.id) }
    }

    /// Called once the new badges are on screen.
    func clearNewBadges() {
        newBadges = []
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
    /// Rarest first (tournament badges stay newest first).
    var badgesByRarity: [Achievement] {
        unlockedAchievements.enumerated()
            .sorted { $0.element.rarity != $1.element.rarity ? $0.element.rarity > $1.element.rarity : $0.offset < $1.offset }
            .map(\.element)
    }

    /// Season points: XP from ranked matches only (practice and players' own quizzes are unranked).
    func seasonPoints(from start: Date?, to end: Date? = nil) -> Int {
        Self.seasonPoints(in: matches, from: start, to: end)
    }

    static func seasonPoints(in records: [MatchRecord], from start: Date?, to end: Date? = nil) -> Int {
        records
            .filter(\.isRanked)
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
        /// When the settings were last edited (nil in saves from before cloud sync).
        var settingsSavedAt: Date? = nil
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }

        settings = PlayerSettings()
        settingsSavedAt = nil
        matches = []
        newBadges = []
        guard let userID,
              let data = UserDefaults.standard.data(forKey: Self.keyPrefix + userID),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        settings = snapshot.settings
        // Older saves allowed level 5; the game only has levels 1–4.
        settings.ceilingLevel = min(max(settings.ceilingLevel, 1), 4)
        settings.startingLevel = min(max(settings.startingLevel, 1), settings.ceilingLevel)
        matches = snapshot.matches
        settingsSavedAt = snapshot.settingsSavedAt
        let waiting = UserDefaults.standard.stringArray(forKey: Self.newBadgesKey + userID) ?? []
        newBadges = unlockedAchievements.filter { waiting.contains($0.id) }
    }

    /// Saves on the phone, then uploads to the cloud copy a moment later.
    private func save() {
        guard !isLoading, userID != nil else { return }
        saveOnPhone()
        cloud?.scheduleUpload()
    }

    private func saveOnPhone() {
        guard let userID else { return }
        let snapshot = Snapshot(email: email, settings: settings, matches: matches,
                                settingsSavedAt: settingsSavedAt)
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
