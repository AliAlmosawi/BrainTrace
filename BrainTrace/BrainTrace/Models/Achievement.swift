//
//  Achievement.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

/// How hard a badge is to get. Decides how its medal looks (BadgeMedal).
enum BadgeRarity: Int, Comparable {
    case common, rare, epic, legendary

    static func < (a: BadgeRarity, b: BadgeRarity) -> Bool { a.rawValue < b.rawValue }

    var title: String {
        switch self {
        case .common: "Common"
        case .rare: "Rare"
        case .epic: "Epic"
        case .legendary: "Legendary"
        }
    }
}

/// One achievement (badge) and the player's progress towards it.
/// Progress is not stored by hand: it is calculated from the player's
/// match history by `AchievementRules`.
struct Achievement: Identifiable, Hashable {
    let id: String
    let title: String
    let detail: String        // e.g. "5 high-tier reasoning solves"
    let iconName: String      // SF Symbol name
    let target: Int           // amount needed to unlock
    let progress: Int         // amount reached so far
    /// Tournament badges: 1, 2 or 3. nil for every other badge.
    var place: Int? = nil

    /// One badge per tournament, for finishing 1st, 2nd or 3rd.
    static func tournament(id: String, place: Int, name: String) -> Achievement {
        Achievement(id: "cup-" + id,
                    title: place == 1 ? "Champion" : place == 2 ? "Runner-up" : "Third Place",
                    detail: "\(ordinal(place)) in \(name)",
                    iconName: place == 1 ? "trophy.fill" : "medal.fill",
                    target: 1, progress: 1, place: place)
    }

    var rarity: BadgeRarity {
        switch place {
        case 1: return .legendary
        case 2: return .epic
        case 3: return .rare
        default: break
        }
        switch id {
        case "marathon-mind": return .legendary
        case "logic-vanguard", "history-buff": return .epic
        case "seven-day-explorer", "clutch-finisher", "tournament-regular": return .rare
        default: return .common
        }
    }

    /// Unlocked once progress reaches the target.
    var isUnlocked: Bool {
        progress >= target
    }

    /// Progress between 0.0 and 1.0, used by progress bars.
    var progressFraction: Double {
        guard target > 0 else { return 0 }
        return min(Double(progress) / Double(target), 1.0)
    }

    /// Text such as "3/5".
    var progressText: String {
        "\(min(progress, target))/\(target)"
    }
}
