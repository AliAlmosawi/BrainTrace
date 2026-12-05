//
//  Theme.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

import SwiftUI

extension Color {
    static let btDeepGreen    = Color(red: 0.13, green: 0.27, blue: 0.25)
    static let btButtonGreen  = Color(red: 0.17, green: 0.39, blue: 0.35)
    static let btTealText     = Color(red: 0.12, green: 0.45, blue: 0.40)
    static let btMintFill     = Color(red: 0.84, green: 0.93, blue: 0.90)
    static let btLavenderFill = Color(red: 0.89, green: 0.88, blue: 0.96)
    static let btPurpleText   = Color(red: 0.36, green: 0.31, blue: 0.63)
    static let btInk          = Color(red: 0.08, green: 0.13, blue: 0.12)
}

struct AppBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.89, green: 0.95, blue: 0.92),
                Color(red: 0.96, green: 0.95, blue: 0.91)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

struct BTButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(kind == .primary ? .white : .btTealText)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(kind == .primary ? Color.btButtonGreen : Color.white)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
