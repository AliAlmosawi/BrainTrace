//
//  AdminQueueView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//

import SwiftUI

// Figma: 16 · Admin question review · 01 / Pending question queue
struct AdminQueueView: View {

    // Demo data only (from the prototype). Nothing is stored or loaded.
    private let drafts: [Draft] = [
        Draft(number: "01", title: "Public library access",
              meta: "Logic · Level 2 · AI generated"),
        Draft(number: "02", title: "Solar microgrid storage",
              meta: "Logic · Level 2 · AI generated"),
        Draft(number: "03", title: "Sensors and offline devices",
              meta: "Logic · Level 4 · AI generated")
    ]

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {

                    BTEyebrow(text: "ADMIN WORKSPACE")

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Quality before play.")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text("Review AI drafts before they enter the public question bank.")
                            .foregroundStyle(Color.btMuted)
                    }

                    // Review summary (dark card)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("REVIEW QUEUE")
                            .font(.caption).bold()
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.75))
                        Text("\(drafts.count) drafts to review")
                            .font(.title2).bold()
                            .foregroundStyle(.white)
                        Text("Pending review · Logic · Levels 2–4")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.btPrimaryDark)
                    )

                    // Draft cards
                    VStack(spacing: 12) {
                        ForEach(drafts) { draft in
                            draftCard(draft)
                        }
                    }

                    Button {
                        // TODO: go to ReviewDraftView (next page)
                    } label: {
                        Text("Review next draft")
                    }
                    .buttonStyle(BTPrimaryButtonStyle())

                    Text("Only approved questions are eligible for public matches. Rejected drafts return for revision.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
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

    private func draftCard(_ draft: Draft) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(draft.number)
                    .font(.footnote.bold())
                    .foregroundStyle(Color.btPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.btCardTint))
                Text(draft.title)
                    .bold()
                    .foregroundStyle(Color.btInk)
            }
            Text(draft.meta)
                .font(.footnote)
                .foregroundStyle(Color.btMuted)

            Button("Review question →") {
                // TODO: go to ReviewDraftView (next page)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.btPrimary)
            .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.btPrimary.opacity(0.08), lineWidth: 1)
        )
    }
}

// One row of demo data
struct Draft: Identifiable {
    let id = UUID()
    let number: String
    let title: String
    let meta: String
}

#Preview {
    NavigationStack { AdminQueueView() }
}
