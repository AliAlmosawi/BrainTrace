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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {

                Text("ADMIN WORKSPACE")
                    .font(.caption).bold()

                Text("Quality before play.")
                    .font(.largeTitle).bold()
                Text("Review AI drafts before they enter the public question bank.")

                // Review summary
                VStack(alignment: .leading, spacing: 4) {
                    Text("REVIEW QUEUE").font(.caption).bold()
                    Text("\(drafts.count) drafts to review").font(.title2).bold()
                    Text("Pending review · Logic · Levels 2–4").font(.footnote)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                // Draft cards
                ForEach(drafts) { draft in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Draft \(draft.number)").font(.caption).bold()
                        Text("\(draft.number)  /  \(draft.title)").bold()
                        Text(draft.meta).font(.footnote)

                        Button("Review question →") {
                            // TODO: go to ReviewDraftView (next page)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                }

                Text("Only approved questions are eligible for public matches. Rejected drafts return for revision.")
                    .font(.footnote)
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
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
    NavigationStack { AdminQueueView() }   // preview only, so the top bar shows
}
