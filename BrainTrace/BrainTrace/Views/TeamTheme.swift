//
//  TeamTheme.swift
//  BrainTrace
//
//  Integration bridge. Each teammate built their screens with their own
//  colour and style names. Instead of rewriting every screen, those names
//  are defined once here and point at the shared palette in Theme.swift,
//  so the whole app looks the same.
//
//  New code should use the names in Theme.swift directly
//  (btPrimary, btPrimaryDark, btCardTint, btInk, btMuted, BrainTraceBackground…).
//

import SwiftUI

// MARK: - Hex colours (used by Dashboard, Profile and Practice screens)

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Names used by Dashboard, Profile, AI Coach & Bot Practice

extension Color {
    static let btDeep       = Color.btPrimaryDark   // dark hero cards
    static let btMint       = Color.btCardTint      // chips, light cards
    static let btBackground = Color.btBgBottom      // page background
    static let btTextDark   = Color.btInk           // headings and body text
    static let btTextMuted  = Color.btMuted         // captions
    static let btStreakBG   = Color(hex: 0xFCEFD0)  // streak pill (warm accent)
    static let btStreakText = Color(hex: 0xB07A1E)
}

// MARK: - Names used by Tournaments

extension Color {
    static let btDeepGreen    = Color.btPrimaryDark
    static let btButtonGreen  = Color.btPrimary
    static let btTealText     = Color.btPrimary
    static let btMintFill     = Color.btCardTint
    static let btLavenderFill = Color(red: 0.89, green: 0.88, blue: 0.96)  // "My events" chips
    static let btPurpleText   = Color(red: 0.36, green: 0.31, blue: 0.63)
}

/// Same gradient as every other screen.
struct AppBackground: View {
    var body: some View { BrainTraceBackground() }
}

struct BTButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(kind == .primary ? Color.white : Color.btPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(kind == .primary ? Color.btPrimary : Color.white)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// "Brain Trace" header used by screens that hide the navigation bar.
struct BrandHeader: View {
    /// Pass an action to show the back arrow. Leave it out on tab screens.
    var onBack: (() -> Void)? = nil

    var body: some View {
        ZStack {
            HStack(spacing: 6) {
                Image(systemName: "brain.head.profile")
                    .foregroundStyle(Color.btPrimary)
                Text("Brain Trace")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.btInk)
            }

            HStack {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color.btPrimary)
                    }
                    .accessibilityLabel("Back")
                }
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

/// 125 → "02:05"
func clockText(_ seconds: Int) -> String {
    String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

extension View {
    /// White (or tinted) rounded card. Used by Tournaments and Profile
    /// (both teammates had a `btCard()` with almost the same look).
    func btCard(fill: Color = .white) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20).fill(fill))
    }
}

// MARK: - Previews

extension View {
    /// Every shared object the app puts in the environment, for #Preview blocks.
    func previewEnvironment() -> some View {
        self
            .environment(AuthService())
            .environment(AppState())
            .environment(TournamentStore())
        .environment(PlayerStore.shared)
            .environment(DemoSession())
    }
}
