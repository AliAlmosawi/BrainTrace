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
    @State private var displayName = ""
    @State private var handle = ""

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
                        VStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(Color.btCardTint)
                                    .frame(width: 96, height: 96)
                                Text(initials(from: displayName))
                                    .font(.title).bold()
                                    .foregroundStyle(Color.btPrimary)
                            }
                            Text("Edit avatar")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.btPrimary)
                        }
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("DISPLAY NAME").font(.caption).bold()
                                .tracking(1.0)
                                .foregroundStyle(Color.btMuted)
                            TextField("Ari Kim", text: $displayName)
                                .btTextFieldStyle()
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("HANDLE").font(.caption).bold()
                                .tracking(1.0)
                                .foregroundStyle(Color.btMuted)
                            TextField("@ari.k", text: $handle)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .btTextFieldStyle()
                            // Static text for now. The real check comes in Sprint 3.
                            if !handle.isEmpty {
                                Label("Available — looks good!", systemImage: "checkmark")
                                    .font(.footnote)
                                    .foregroundStyle(Color.btPrimary)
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
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
    }

    private func initials(from name: String) -> String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        let result = String(letters).uppercased()
        return result.isEmpty ? "AK" : result
    }
}

#Preview {
    NavigationStack { IdentityView() }
        .environment(AuthService())
}
