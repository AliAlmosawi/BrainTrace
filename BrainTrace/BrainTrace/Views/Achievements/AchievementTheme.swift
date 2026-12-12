//
//  AchievementTheme.swift
//  BrainTrace
//
//  Features #9 and #10
//  Author: Mujtaba Albeladi (202408648)
//
//  Same values as the group theme in Dashboard/Theme.swift (#2), so these screens
//  match the dashboard exactly. Kept in its own namespace so the branches merge
//  without clashes; after merging it can point straight at Color.btPrimary etc.
//

import SwiftUI

enum AchievementTheme {
    static let teal = Color(red: 47 / 255, green: 107 / 255, blue: 99 / 255)       // #2F6B63 btPrimary
    static let deepTeal = Color(red: 31 / 255, green: 63 / 255, blue: 59 / 255)    // #1F3F3B btDeep
    static let accent = teal                                                        // small labels
    static let mint = Color(red: 227 / 255, green: 240 / 255, blue: 234 / 255)      // #E3F0EA btMint
    static let canvas = Color(red: 246 / 255, green: 246 / 255, blue: 244 / 255)    // #F6F6F4 btBackground

    /// Same gradient as the dashboard: mint at the top fading into the background.
    static let background = LinearGradient(
        colors: [mint.opacity(0.7), canvas],
        startPoint: .top,
        endPoint: .bottom
    )
    static let card = Color.white
}
