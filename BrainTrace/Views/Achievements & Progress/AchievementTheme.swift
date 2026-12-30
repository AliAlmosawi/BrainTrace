//
//  AchievementTheme.swift
//  BrainTrace
//
//  Features #9 and #10
//  Author: Mujtaba Albeladi (202408648)
//
//  Integration: now points straight at the shared group theme (Theme.swift),
//  as planned in the original comment, so these screens match the rest of the app.
//

import SwiftUI

enum AchievementTheme {
    static let teal = Color.btPrimary
    static let deepTeal = Color.btPrimaryDark
    static let accent = teal                       // small labels
    static let mint = Color.btCardTint
    static let canvas = Color.btBgBottom

    /// Same gradient as every other screen.
    static let background = LinearGradient(
        colors: [Color.btBgTop, Color.btBgBottom],
        startPoint: .top,
        endPoint: .bottom
    )
    static let card = Color.btSurface
}
