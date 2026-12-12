//
//  Theme.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 05/12/2026.
//

import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    static let btPrimary    = Color(hex: 0x2F6B63) // buttons, active tab
    static let btDeep       = Color(hex: 0x1F3F3B) // Quick play card
    static let btMint       = Color(hex: 0xE3F0EA) // chips, active tab pill
    static let btBackground = Color(hex: 0xF6F6F4)
    static let btTextDark   = Color(hex: 0x1B2B28)
    static let btTextMuted  = Color(hex: 0x7A8A86)
    static let btStreakBG   = Color(hex: 0xFCEFD0)
    static let btStreakText = Color(hex: 0xB07A1E)
}
