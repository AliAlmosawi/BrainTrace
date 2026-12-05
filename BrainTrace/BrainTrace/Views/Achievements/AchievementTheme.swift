//
//  AchievementTheme.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//
//  Colours from Figma section 15. Kept in its own namespace so it doesn't
//  clash with the group theme; switch to the shared theme once it is merged.
//

import SwiftUI

enum AchievementTheme {
    static let deepTeal = Color(red: 0.11, green: 0.24, blue: 0.25)     // level card
    static let teal = Color(red: 0.18, green: 0.42, blue: 0.40)         // buttons, chart
    static let accent = Color(red: 0.16, green: 0.48, blue: 0.43)       // small labels
    static let background = LinearGradient(
        colors: [Color(red: 0.95, green: 0.97, blue: 0.95),
                 Color(red: 0.98, green: 0.97, blue: 0.93)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let card = Color.white
}
