//
//  SuspendedView.swift
//  BrainTrace
//
//  Feature 15 · Admin Management (Mujtaba).
//  What a suspended player sees instead of the app, with one message to the admins
//  in case it was a mistake. It goes away by itself
//  as soon as an admin reinstates them.
//

import SwiftUI

struct SuspendedView: View {
    let suspension: Suspension
    @Environment(AuthService.self) private var auth

    @State private var message = ""
    @FocusState private var isTyping: Bool
    @State private var isSending = false
    @State private var errorMessage: String?

    private var trimmedMessage: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ZStack {
            BrainTraceBackground()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Image(systemName: "exclamationmark.octagon")
                            .font(.system(size: 44))
                            .foregroundStyle(Color.bpRoseText)
                            .accessibilityHidden(true)
                            .padding(.top, 40)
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
                        }
                        if let appeal = suspension.appeal {
                            sentAppeal(appeal)
                        } else {
                            appealForm
                        }
                        // In the scroll area, not pinned: pinned, it sat on top of the message
                        // box while typing and was easy to tap by accident.
                        Button("Log out") { try? auth.signOut() }
                            .buttonStyle(BTSecondaryButtonStyle())
                            .padding(.top, 24)
                    }
                    .btReadableWidth()
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
    }

    // MARK: Appeal (one message per suspension)

    private var appealForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Think this is a mistake?")
                .font(.headline)
                .foregroundStyle(Color.btInk)
            TextField("Tell the admins what happened", text: $message, axis: .vertical)
                .lineLimit(3...6)
                .btTextFieldStyle()
                .focused($isTyping)
                // Return makes a new line here, so Done closes the keyboard to reach Send.
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { isTyping = false }
                    }
                }
                .onChange(of: message) {
                    if message.count > Suspension.appealLimit {
                        message = String(message.prefix(Suspension.appealLimit))
                    }
                }
            HStack {
                Text("You can send one message.")
                Spacer()
                Text("\(message.count)/\(Suspension.appealLimit)")
            }
            .font(.caption)
            .foregroundStyle(Color.btMuted)

            if let errorMessage { BTErrorText(message: errorMessage) }

            Button(action: send) {
                if isSending { ProgressView().tint(.btActionInk) } else { Text("Send to the admins") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isSending || trimmedMessage.isEmpty)
            .opacity(trimmedMessage.isEmpty ? 0.5 : 1)
        }
    }

    private func sentAppeal(_ appeal: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Message sent", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(Color.btPrimary)
            Text("\"\(appeal)\"")
                .foregroundStyle(Color.btInk)
            Text("The admins can read it. If they reinstate you, the app opens again by itself.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
    }

    /// Once it's saved, SuspensionWatcher brings back the suspension with the message in it.
    private func send() {
        isSending = true
        errorMessage = nil
        Task {
            do {
                try await AdminService.appeal(trimmedMessage)
            } catch {
                errorMessage = "Your message couldn't be sent. Check your connection and try again."
            }
            isSending = false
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
