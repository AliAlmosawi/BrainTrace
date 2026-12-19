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

    /// Letters, numbers, dots and underscores, 3–20 characters (an optional leading @ is ignored).
    private var handleIsValid: Bool {
        let body = handle.hasPrefix("@") ? String(handle.dropFirst()) : handle
        return (3...20).contains(body.count)
            && body.allSatisfy { $0.isLetter || $0.isNumber || $0 == "." || $0 == "_" }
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
                            // Format check only; checking that no one else has the handle needs Firestore.
                            if !handle.isEmpty {
                                if handleIsValid {
                                    Label("Valid handle", systemImage: "checkmark")
                                        .font(.footnote)
                                        .foregroundStyle(Color.btPrimary)
                                } else {
                                    Text("Use 3–20 letters, numbers, dots or underscores.")
                                        .font(.footnote)
                                        .foregroundStyle(.red)
                                }
                            }
                        }

                        Text("Your handle and avatar appear in rooms and rankings. You can change them anytime.")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    }
                    .padding()
                }

                VStack(spacing: 12) {
                    NavigationLink {
                        InterestsView()
                    } label: {
                        Text("Continue")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())
                    .disabled(!handle.isEmpty && !handleIsValid)

                    Button {
                        dismiss()
                    } label: {
                        Text("Cancel")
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
        .onChange(of: handle) { save() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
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
