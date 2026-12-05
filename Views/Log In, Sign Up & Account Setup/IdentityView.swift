//
//  IdentityView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Sign up · 02 / Choose identity (Setup · Step 1 of 2)
struct IdentityView: View {
    @Environment(\.dismiss) private var dismiss   // lets Cancel go back one page
    @State private var displayName = ""           // not stored anywhere
    @State private var handle = ""                // not stored anywhere

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Text("YOUR PROFILE · STEP 1 OF 2")
                        .font(.caption).bold()

                    Text("Make it yours")
                        .font(.largeTitle).bold()
                    Text("A curious mind deserves a name.")

                    Text("DISPLAY NAME").font(.caption).bold()
                    TextField("Ari Kim", text: $displayName)
                        .textFieldStyle(.roundedBorder)

                    Text("HANDLE").font(.caption).bold()
                    TextField("@ari.k", text: $handle)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    // Static text for now. The real check comes in Sprint 3.
                    Text("✓ Available — looks good!")
                        .font(.footnote)

                    Text("Your handle and avatar appear in rooms and rankings. You can change them anytime.")
                        .font(.footnote)
                }
                .padding()
            }

            VStack(spacing: 12) {
                NavigationLink {
                    InterestsView()                   // Continue goes here
                } label: {
                    Text("Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    dismiss()
                } label: {
                    Text("Cancel").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding()
        }
    }
}

#Preview {
    IdentityView()
}
