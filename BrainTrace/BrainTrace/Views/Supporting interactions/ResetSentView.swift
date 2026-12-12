//
//  ResetSentView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Reset email sent (page 2 of 4)
struct ResetSentView: View {
    @Environment(\.dismiss) private var dismiss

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
                            Image(systemName: "envelope")
                                .font(.title)
                                .foregroundStyle(Color.btPrimary)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Reset link requested")
                                .font(.largeTitle).bold()
                                .foregroundStyle(Color.btInk)
                            Text("In the live app, a link would be emailed if the account exists.")
                                .foregroundStyle(Color.btMuted)
                        }

                        BTCard {
                            Text("For this prototype, open the demo reset link below. You can return and try a different email.")
                                .font(.footnote)
                                .foregroundStyle(Color.btMuted)
                        }
                    }
                    .padding()
                }

                VStack(spacing: 12) {
                    NavigationLink {
                        NewPasswordView()
                    } label: {
                        Text("Open demo reset link")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())

                    Button {
                        dismiss()
                    } label: {
                        Text("Try a different email")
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
}

#Preview {
    NavigationStack { ResetSentView() }
}
