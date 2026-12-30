//
//  Avatar.swift
//  BrainTrace
//
//  Feature 1 · Sign Up, Login & Profile (Sayed Ali): "Choose an avatar".
//  An avatar is a small recipe (head shape, colours, eyes, extra) that
//  AvatarView draws as vector art, so it stays sharp at any size and is
//  tiny to save. Original artwork in the style of the Brain Trace mascot.
//

import SwiftUI

struct AvatarStyle: Codable, Hashable {
    var head: Head
    var color: Int          // index into AvatarPalette.bodies
    var background: Int     // index into AvatarPalette.backgrounds
    var eyes: Eyes
    var extra: Extra

    enum Head: String, Codable, CaseIterable, Identifiable {
        case cloud, round, bean
        var id: String { rawValue }
        var title: String {
            switch self {
            case .cloud: "Curly"
            case .round: "Round"
            case .bean:  "Bean"
            }
        }
    }

    enum Eyes: String, Codable, CaseIterable, Identifiable {
        case wide, happy, sleepy, dots
        var id: String { rawValue }
        var title: String {
            switch self {
            case .wide:   "Curious"
            case .happy:  "Happy"
            case .sleepy: "Calm"
            case .dots:   "Simple"
            }
        }
    }

    enum Extra: String, Codable, CaseIterable, Identifiable {
        case none, glasses, gradCap, headphones, beanie, bow, sprout
        var id: String { rawValue }
        var title: String {
            switch self {
            case .none:       "None"
            case .glasses:    "Glasses"
            case .gradCap:    "Grad cap"
            case .headphones: "Headphones"
            case .beanie:     "Beanie"
            case .bow:        "Bow"
            case .sprout:     "Sprout"
            }
        }
    }

    /// Ready-made characters shown first in the picker.
    static let presets: [AvatarStyle] = [
        AvatarStyle(head: .cloud, color: 0, background: 1, eyes: .wide,   extra: .glasses),
        AvatarStyle(head: .round, color: 2, background: 0, eyes: .happy,  extra: .gradCap),
        AvatarStyle(head: .bean,  color: 4, background: 3, eyes: .wide,   extra: .headphones),
        AvatarStyle(head: .cloud, color: 3, background: 2, eyes: .happy,  extra: .bow),
        AvatarStyle(head: .round, color: 1, background: 4, eyes: .sleepy, extra: .sprout),
        AvatarStyle(head: .bean,  color: 5, background: 0, eyes: .dots,   extra: .beanie),
        AvatarStyle(head: .cloud, color: 6, background: 3, eyes: .sleepy, extra: .none),
        AvatarStyle(head: .round, color: 7, background: 1, eyes: .wide,   extra: .headphones),
        AvatarStyle(head: .bean,  color: 2, background: 5, eyes: .happy,  extra: .glasses),
        AvatarStyle(head: .round, color: 3, background: 5, eyes: .dots,   extra: .beanie),
        AvatarStyle(head: .cloud, color: 4, background: 4, eyes: .wide,   extra: .gradCap),
        AvatarStyle(head: .bean,  color: 1, background: 2, eyes: .sleepy, extra: .bow),
    ]
}

/// Muted colours that sit well with the app's greens and creams.
enum AvatarPalette {
    struct RGB: Hashable {
        let r, g, b: Double
        var color: Color { Color(red: r, green: g, blue: b) }
        func shaded(_ f: Double) -> Color { Color(red: r * f, green: g * f, blue: b * f) }
    }

    static let bodies: [RGB] = [
        RGB(r: 0.21, g: 0.43, b: 0.40),   // mascot teal
        RGB(r: 0.47, g: 0.63, b: 0.51),   // sage
        RGB(r: 0.87, g: 0.67, b: 0.31),   // mustard
        RGB(r: 0.81, g: 0.47, b: 0.37),   // terracotta
        RGB(r: 0.38, g: 0.54, b: 0.70),   // dusty blue
        RGB(r: 0.60, g: 0.51, b: 0.73),   // lavender
        RGB(r: 0.86, g: 0.57, b: 0.60),   // rose
        RGB(r: 0.30, g: 0.33, b: 0.36),   // charcoal
    ]

    static let backgrounds: [RGB] = [
        RGB(r: 0.98, g: 0.95, b: 0.89),   // cream
        RGB(r: 0.87, g: 0.93, b: 0.89),   // mint
        RGB(r: 0.99, g: 0.89, b: 0.84),   // peach
        RGB(r: 0.86, g: 0.91, b: 0.97),   // sky
        RGB(r: 0.92, g: 0.89, b: 0.97),   // lilac
        RGB(r: 0.95, g: 0.91, b: 0.80),   // sand
    ]

    static let ink = RGB(r: 0.10, g: 0.15, b: 0.14)
}
