//
//  AchievementsViewModel.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation
import Combine

/// Shared by the Showcase screen, the Mastery history screen and the edit sheet.
/// Loads match history from the service and exposes ready-to-show values.
final class AchievementsViewModel: ObservableObject {

    // MARK: - State

    @Published private(set) var records: [MatchRecord] = []
    @Published private(set) var achievements: [Achievement] = []
    @Published private(set) var pinnedIDs: [String] = []
    @Published var selectedPeriod: MasteryPeriod = .thirtyDays
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?

    /// Integration: the signed-in player's own name and handle.
    var playerName: String { PlayerStore.shared.displayName }
    var username: String { PlayerStore.shared.handle }

    /// Most badges a player can pin to the showcase.
    let maxPinned = ShowcaseStorage.maxPinned

    private let service: AchievementServiceProtocol
    private let defaults: UserDefaults

    init(service: AchievementServiceProtocol = AchievementService(),
         defaults: UserDefaults = .standard) {
        self.service = service
        self.defaults = defaults
    }

    // MARK: - Loading

    func load() async {
        isLoading = true
        errorMessage = nil
        do {
            records = try await service.fetchMatchHistory()
            achievements = ProgressCalculator.achievements(from: records)
            pinnedIDs = loadPinnedIDs()
        } catch {
            errorMessage = "Couldn't load your progress. \(error.localizedDescription)"
        }
        isLoading = false
    }

    // MARK: - Showcase screen

    var experience: Int { ProgressCalculator.experience(from: records) }
    var level: Int { ProgressCalculator.level(forExperience: experience) }
    var levelTitle: String { ProgressCalculator.levelTitle(for: level) }
    var matchesPlayed: Int { records.count }
    var accuracyPercent: Int { Int((ProgressCalculator.overallAccuracy(of: records) * 100).rounded()) }
    var streak: Int { ProgressCalculator.currentStreak(in: records) }

    var streakHeadline: String {
        switch streak {
        case 0:  return "Start a streak today."
        case 1:  return "1 day of curiosity."
        default: return "\(streak) days of curiosity."
        }
    }

    var unlockedAchievements: [Achievement] { achievements.filter { $0.isUnlocked } }
    var lockedAchievements: [Achievement] { achievements.filter { !$0.isUnlocked } }

    /// Pinned badges, in the order the player pinned them.
    var showcase: [Achievement] {
        pinnedIDs.compactMap { id in unlockedAchievements.first { $0.id == id } }
    }

    // MARK: - Mastery history screen

    var periodRecords: [MatchRecord] {
        guard let start = selectedPeriod.startDate(from: Date()) else { return records }
        return records.filter { $0.date >= start }
    }

    /// Mastery per subject today, the same numbers as in the list below the chart.
    var masteryScores: [QuizSubject: Int] {
        ProgressCalculator.masteryScores(in: records)
    }

    /// What the selected period changed, e.g. "Logic +12 · Tech -3".
    var masteryChangesText: String {
        if selectedPeriod == .allTime { return "From all your matches." }
        let changes = ProgressCalculator.masteryChanges(in: records, since: selectedPeriod.startDate(from: Date()))
        return "Last \(selectedPeriod.rawValue): " + (changes ?? "no change")
    }

    var recentTrace: [TraceEntry] {
        ProgressCalculator.trace(allRecords: records,
                                 since: selectedPeriod.startDate(from: Date()),
                                 includeBadges: true)
    }

    /// e.g. "Logic +12 this month"
    var biggestGainText: String? {
        // All time has no earlier period to compare with, so show the strongest subject instead.
        if selectedPeriod == .allTime {
            guard let best = masteryScores.max(by: { $0.value < $1.value }), best.value > 0 else { return nil }
            return "Strongest: \(best.key.rawValue) \(best.value)"
        }
        guard let gain = ProgressCalculator.biggestGain(in: records,
                                                        since: selectedPeriod.startDate(from: Date())) else { return nil }
        let suffix: String
        switch selectedPeriod {
        case .sevenDays:  suffix = "this week"
        case .thirtyDays: suffix = "this month"
        case .allTime:    suffix = "overall"
        }
        return "\(gain.subject.rawValue) +\(gain.gain) \(suffix)"
    }

    var periodRangeText: String {
        guard let start = selectedPeriod.startDate(from: Date()) else {
            return "All matches · Accuracy, difficulty & consistency"
        }
        let format = Date.FormatStyle().day().month(.abbreviated)
        return "\(start.formatted(format))–\(Date().formatted(format)) · Accuracy, difficulty & consistency"
    }

    /// The full record behind a recent-trace row, for the match detail screen.
    func record(for entry: TraceEntry) -> MatchRecord? {
        records.first { $0.id == entry.id }
    }

    // MARK: - Editing the showcase

    func isPinned(_ achievement: Achievement) -> Bool {
        pinnedIDs.contains(achievement.id)
    }

    var canPinMore: Bool { pinnedIDs.count < maxPinned }

    /// Pins or unpins an unlocked badge. Locked badges and a full showcase are ignored.
    func togglePin(_ achievement: Achievement) {
        if let index = pinnedIDs.firstIndex(of: achievement.id) {
            pinnedIDs.remove(at: index)
        } else if achievement.isUnlocked && canPinMore {
            pinnedIDs.append(achievement.id)
        }
        savePinnedIDs()
    }

    // MARK: - Saving pinned badges

    /// Saved on the device and synced to the account by Cloud Progress Sync (A4).
    private func loadPinnedIDs() -> [String] {
        let unlockedIDs = Set(unlockedAchievements.map { $0.id })
        if let saved = ShowcaseStorage.load(defaults) {
            return saved.filter { unlockedIDs.contains($0) }
        }
        // First visit: pin the first unlocked badges. Saved without a date, so a showcase
        // chosen on another phone always wins once it arrives.
        let first = Array(unlockedAchievements.prefix(maxPinned).map { $0.id })
        if !first.isEmpty { ShowcaseStorage.save(first, defaults, savedAt: nil, syncs: false) }
        return first
    }

    private func savePinnedIDs() {
        ShowcaseStorage.save(pinnedIDs, defaults)
    }
}

/// Where pinned badge IDs are kept. Shared so Tie Breaker can pin a badge it just unlocked.
/// Saved on the device and synced to the account by Cloud Progress Sync (A4).
enum ShowcaseStorage {
    /// Integration: one showcase per account, so accounts on the same phone don't share badges.
    static var key: String { "achievements.pinnedIDs." + (PlayerStore.shared.userID ?? "signed-out") }
    static let maxPinned = 3

    static func load(_ defaults: UserDefaults = .standard) -> [String]? {
        defaults.stringArray(forKey: key)
    }

    /// Integration (A4 · Cloud Progress Sync): also notes when it changed and uploads it,
    /// so the showcase follows the account to other phones.
    static func save(_ ids: [String], _ defaults: UserDefaults = .standard,
                     savedAt: Date? = Date(), syncs: Bool = true) {
        defaults.set(ids, forKey: key)
        defaults.set(savedAt, forKey: key + ".savedAt")
        if syncs { PlayerStore.shared.showcaseChanged() }
    }

    static func savedAt(_ defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: key + ".savedAt") as? Date
    }

    /// Pins a badge if there is room. Returns false when the showcase is already full.
    @discardableResult
    static func pin(_ id: String, defaults: UserDefaults = .standard) -> Bool {
        let unlocked = Set(PlayerStore.shared.unlockedAchievements.map(\.id))
        var ids = (load(defaults) ?? []).filter { unlocked.contains($0) }
        guard !ids.contains(id) else { return true }
        guard ids.count < maxPinned else { return false }
        ids.append(id)
        save(ids, defaults)
        return true
    }
}
