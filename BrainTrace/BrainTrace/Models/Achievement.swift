//
//  Achievement.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//

import Foundation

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
