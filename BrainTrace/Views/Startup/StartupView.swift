//
//  StartupView.swift
//  BrainTrace
//
//  First screen on every launch: pick Normal run (the real app) or
//  Testing mode (developer dashboard).
//

import SwiftUI

struct StartupView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 28) {
                Spacer()

                VStack(spacing: 10) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 52))
                        .foregroundStyle(Color.btPrimary)
                    Text("Brain Trace")
                        .font(.largeTitle).bold()
                        .foregroundStyle(Color.btInk)
                    Text("Choose how to start.")
                        .foregroundStyle(Color.btMuted)
                }

                Spacer()

                VStack(spacing: 14) {
                    optionCard(
                        icon: "person.fill",
                        title: "Normal run",
                        detail: "The real app: welcome, sign up or log in, then your dashboard.",
                        prominent: true
                    ) {
                        appState.mode = .normal
                    }

                    // Security: Testing mode only exists in test (Debug) builds.
                    #if DEBUG
                    optionCard(
                        icon: "wrench.and.screwdriver",
                        title: "Testing mode",
                        detail: "Open individual screens directly for demos and checks.",
                        prominent: false
                    ) {
                        appState.mode = .testing
                    }
                    #endif
                }

                Text("Testing mode is only in test builds and never skips sign-in.")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 8)
            }
            .padding()
        }
    }

    private func optionCard(icon: String, title: String, detail: String,
                            prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(prominent ? Color.white : Color.btPrimary)
                    .frame(width: 44, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(prominent ? Color.white.opacity(0.15) : Color.btCardTint)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(prominent ? Color.white : Color.btInk)
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(prominent ? Color.white.opacity(0.85) : Color.btMuted)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(prominent ? Color.white.opacity(0.8) : Color.btMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(prominent ? AnyShapeStyle(LinearGradient.btHero) : AnyShapeStyle(Color.btSurface))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.btPrimary.opacity(prominent ? 0 : 0.15), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    StartupView()
        .environment(AppState())
}
