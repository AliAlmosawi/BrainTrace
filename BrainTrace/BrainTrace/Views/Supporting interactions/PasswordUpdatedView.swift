//
//  PasswordUpdatedView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Password updated (page 4 of 4)
struct PasswordUpdatedView: View {
    /// Returns to Settings.
    var onDone: () -> Void = {}

    var body: some View {
        ZStack {
            BrainTraceBackground()

            VStack(spacing: 0) {

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        ZStack {
                            Circle()
                                .fill(Color.btCardTint)
                                .frame(width: 72, height: 72)
                            Image(systemName: "checkmark")
                                .font(.title.weight(.bold))
                                .foregroundStyle(Color.btPrimary)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Password updated")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("Your password has been changed. Use the new one next time you log in.")
                                .foregroundStyle(Color.btMuted)
                        }
                    }
                    .btReadableWidth()
                    .padding()
                }

                VStack {
                    Button("Back to settings", action: onDone)
                        .buttonStyle(BTPrimaryButtonStyle())
                }
                .padding()
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
    }
}

#Preview {
    NavigationStack { PasswordUpdatedView() }
}
