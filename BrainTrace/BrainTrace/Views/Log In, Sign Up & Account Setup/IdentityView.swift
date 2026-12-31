//
//  IdentityView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Sign up · 02 / Choose identity (Setup · Step 1 of 2)
struct IdentityView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PlayerStore.self) private var player
    @State private var displayName = ""
    @State private var handle = ""
    @State private var showAvatarPicker = false
    // Unique handle check (Firestore handles/{handle})
    @State private var availability: HandleAvailability?
    @State private var isClaiming = false
    @State private var claimError: String?
    @State private var goNext = false

    private var handleIsValid: Bool { HandleRules.isValid(handle) }
    private var canContinue: Bool {
        handle.isEmpty || (handleIsValid && availability != .taken && !isClaiming)
    }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        BTEyebrow(text: "YOUR PROFILE · STEP 1 OF 2")

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Make it yours")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("A curious mind deserves a name.")
                                .foregroundStyle(Color.btMuted)
                        }

                        // Progress indicator (step 1 of 2)
                        HStack(spacing: 6) {
                            Capsule().fill(Color.btPrimary).frame(height: 4)
                            Capsule().fill(Color.btPrimary.opacity(0.2)).frame(height: 4)
                        }
                        .padding(.vertical, 4)

                        // Avatar
                        Button { showAvatarPicker = true } label: {
                            VStack(spacing: 8) {
                                if let avatar = player.settings.avatar {
                                    AvatarView(style: avatar, size: 96)
                                } else {
                                    Text(initials(from: displayName))
                                        .font(.title).bold()
                                        .foregroundStyle(Color.btPrimary)
                                        .frame(width: 96, height: 96)
                                        .background(Color.btCardTint, in: Circle())
                                }
                                Text(player.settings.avatar == nil ? "Choose avatar" : "Edit avatar")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.btPrimary)
                            }
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("DISPLAY NAME").font(.caption).bold()
                                .tracking(1.0)
                                .foregroundStyle(Color.btMuted)
                            TextField("Your name", text: $displayName)
                                .btTextFieldStyle()
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("HANDLE").font(.caption).bold()
                                .tracking(1.0)
                                .foregroundStyle(Color.btMuted)
                            TextField("@yourhandle", text: $handle)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .btTextFieldStyle()
                            if !handle.isEmpty {
                                handleStatus
                            }
                        }

                        Text("Your handle and avatar appear in rooms and rankings. You can change them anytime.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                    .btReadableWidth()
                    .padding()
                }

                VStack(spacing: 12) {
                    if let claimError { BTErrorText(message: claimError) }

                    Button {
                        continueTapped()
                    } label: {
                        if isClaiming { ProgressView().tint(.btActionInk) }
                        else { Text("Continue") }
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(!canContinue)

                    // The account already exists, so this only goes back a step.
                    Button {
                        dismiss()
                    } label: {
                        Text("Back")
                    }
                    .buttonStyle(BTSecondaryButtonStyle())
                }
                .padding()
            }
        }
        .sheet(isPresented: $showAvatarPicker) {
            AvatarPickerView(avatar: Bindable(player).settings.avatar)
        }
        .onAppear {
            displayName = player.settings.displayName
            handle = player.settings.handle
        }
        // Integration: save what the player types to their account
        .onChange(of: displayName) { save() }
        .onChange(of: handle) {
            save()
            claimError = nil
        }
        // Checks the handle half a second after the player stops typing.
        .task(id: handle) {
            availability = nil
            guard handleIsValid else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            let result = await HandleService.availability(of: handle)
            if !Task.isCancelled { availability = result }
        }
        .navigationDestination(isPresented: $goNext) { InterestsView() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
    }

    @ViewBuilder
    private var handleStatus: some View {
        let shown = HandleRules.normalized(handle)
        if !handleIsValid {
            Text("Use \(HandleRules.rule)")
                .font(.footnote)
                .foregroundStyle(Color.btDanger)
        } else {
            switch availability {
            case nil:
                Label("Checking \(shown)…", systemImage: "hourglass")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            case .available:
                Label("\(shown) is free", systemImage: "checkmark")
                    .font(.footnote)
                    .foregroundStyle(Color.btPrimary)
            case .taken:
                Label("\(shown) is taken. Try another one.", systemImage: "xmark.circle")
                    .font(.footnote)
                    .foregroundStyle(Color.btDanger)
            case .unknown:
                Label("Valid handle", systemImage: "checkmark")
                    .font(.footnote)
                    .foregroundStyle(Color.btPrimary)
            }
        }
    }

    /// Reserves the handle so nobody else can take it, then moves to step 2.
    private func continueTapped() {
        guard !handle.isEmpty else { goNext = true; return }
        isClaiming = true
        claimError = nil
        Task {
            do {
                try await HandleService.claim(handle)
                goNext = true
            } catch {
                availability = .taken
                claimError = error.localizedDescription
            }
            isClaiming = false
        }
    }

    private func initials(from name: String) -> String {
        PlayerStore.initials(of: name)
    }

    private func save() {
        let name = displayName.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { player.settings.displayName = name }
        if !handle.isEmpty && handleIsValid {
            player.settings.handle = handle.hasPrefix("@") ? handle : "@" + handle
        }
    }
}

#Preview {
    NavigationStack { IdentityView() }
        .previewEnvironment()
}

/// Handle format shared by sign-up (IdentityView) and Edit profile.
enum HandleRules {
    /// Letters, numbers, dots and underscores, 3–20 characters (an optional leading @ is ignored).
    static func isValid(_ handle: String) -> Bool {
        let body = handle.hasPrefix("@") ? String(handle.dropFirst()) : handle
        return (3...20).contains(body.count)
            && body.allSatisfy { $0.isLetter || $0.isNumber || $0 == "." || $0 == "_" }
    }

    /// Adds the leading @ if it's missing.
    static func normalized(_ handle: String) -> String {
        let trimmed = handle.trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix("@") ? trimmed : "@" + trimmed
    }

    static let rule = "3–20 letters, numbers, dots or underscores."
}
