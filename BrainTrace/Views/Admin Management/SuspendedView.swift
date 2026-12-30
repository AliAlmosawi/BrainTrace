//
//  SuspendedView.swift
//  BrainTrace
//
//  Feature 15 · Admin Management (Mujtaba).
//  What a suspended player sees instead of the app. It goes away by itself
//  as soon as an admin reinstates them.
//

import SwiftUI

struct SuspendedView: View {
    let suspension: Suspension
    @Environment(AuthService.self) private var auth

    var body: some View {
        ZStack {
            BrainTraceBackground()
            VStack(alignment: .leading, spacing: 18) {
                Spacer()
                Image(systemName: "exclamationmark.octagon")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.bpRoseText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your account is suspended")
                        .font(.largeTitle).bold()
                        .foregroundStyle(Color.btInk)
                    Text("An admin suspended this account: \(suspension.reason.label.lowercased()).")
                        .foregroundStyle(Color.btMuted)
                    if !suspension.note.isEmpty {
                        Text("\"\(suspension.note)\"")
                            .foregroundStyle(Color.btInk)
                    }
                    Text("If you think this is a mistake, contact your Brain Trace admin.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                        .padding(.top, 4)
                }
                Spacer()
                Button("Log out") { try? auth.signOut() }
                    .buttonStyle(BTSecondaryButtonStyle())
            }
            .padding()
        }
    }
}

extension View {
    /// Shows `SuspendedView` instead of this view while the signed-in player is suspended.
    func suspensionGate() -> some View { modifier(SuspensionGate()) }
}

private struct SuspensionGate: ViewModifier {
    @Environment(AuthService.self) private var auth
    @State private var watcher = SuspensionWatcher()

    func body(content: Content) -> some View {
        Group {
            if let suspension = watcher.suspension {
                SuspendedView(suspension: suspension)
            } else {
                content
            }
        }
        .onChange(of: auth.user?.uid, initial: true) {
            watcher.watch(auth.user?.uid)
        }
    }
}
