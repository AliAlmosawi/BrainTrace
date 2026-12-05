//
//  PasswordUpdatedView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: Supporting interactions · Password updated (page 4 of 4)
struct PasswordUpdatedView: View {

    var body: some View {
        VStack(spacing: 0) {

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    Image(systemName: "checkmark.circle")
                        .font(.largeTitle)

                    Text("Password updated")
                        .font(.largeTitle).bold()
                    Text("Password-reset flow complete. This confirmation is simulated; no real password has been changed.")
                }
                .padding()
            }

            VStack {
                NavigationLink {
                    LoginView()
                } label: {
                    Text("Back to Log in").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
        }
        .navigationBarBackButtonHidden(true)   // the flow is finished, so no going back
    }
}

#Preview {
    PasswordUpdatedView()
}
