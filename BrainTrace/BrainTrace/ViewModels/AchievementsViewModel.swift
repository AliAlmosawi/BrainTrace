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
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    /// Placeholder until Log In & Account Setup (#1) is merged.
    let playerName = "Mujtaba"
    let username = "@mujtaba"

    /// Most badges a player can pin to the showcase.
    let maxPinned = 3

    private let service: AchievementServiceProtocol
    private let defaults: UserDefaults
    private let pinnedKey = "achievements.pinnedIDs"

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

    /// Mastery per subject using only matches in the selected period.
    var masteryScores: [QuizSubject: Int] {
        ProgressCalculator.masteryScores(in: periodRecords)
    }

    var recentTrace: [TraceEntry] {
        ProgressCalculator.trace(allRecords: records,
                                 since: selectedPeriod.startDate(from: Date()))
    }

    /// e.g. "Logic +12 this month"
    var biggestGainText: String? {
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

    /// Saved on the device for now; moves to the player's Firestore profile next sprint.
    private func loadPinnedIDs() -> [String] {
        let unlockedIDs = Set(unlockedAchievements.map { $0.id })
        if let saved = defaults.stringArray(forKey: pinnedKey) {
            return saved.filter { unlockedIDs.contains($0) }
        }
        // First visit: pin the first unlocked badges.
        return Array(unlockedAchievements.prefix(maxPinned).map { $0.id })
    }

    private func savePinnedIDs() {
        defaults.set(pinnedIDs, forKey: pinnedKey)
    }
}
