//
//  ResetSentView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Reset email sent (page 2 of 4)
struct ResetSentView: View {
    @Environment(\.dismiss) private var dismiss   // goes back one page

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Image(systemName: "envelope")
                        .font(.largeTitle)

                    Text("Reset link requested")
                        .font(.largeTitle).bold()
                    Text("In the live app, a link would be emailed if the account exists.")
                    Text("For this prototype, open the demo reset link below. You can return and try a different email.")
                        .font(.footnote)
                }
                .padding()
            }

            VStack(spacing: 12) {
                NavigationLink {
                    NewPasswordView()
                } label: {
                    Text("Open demo reset link").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    dismiss()
                } label: {
                    Text("Try a different email").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding()
        }
    }
}

#Preview {
    ResetSentView()
}
