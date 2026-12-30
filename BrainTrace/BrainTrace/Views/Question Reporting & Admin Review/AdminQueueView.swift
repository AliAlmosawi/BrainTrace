//
//  AdminQueueView.swift
//  BrainTrace
//
//  Created by 202405483 on 04/12/2026.
//
//  Feature 14 · Admin Review (Sayed Ali).
//  Figma: 16 · Admin question review · 01 / Pending question queue.
//  Live list of everything waiting for an admin: questions players reported
//  and quizzes sent from the Quiz Creator (Firestore reviewQueue, status "open").
//

import SwiftUI

struct AdminQueueView: View {

    @State private var queue = ReviewQueue()
    @State private var openID: String?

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
                        Text("Check reported questions and new quizzes before they reach players.")
                            .foregroundStyle(Color.btMuted)
                    }

                    summaryCard

                    // Approved questions can be taken back out of the game.
                    NavigationLink {
                        ApprovedQuestionsView()
                    } label: {
                        BTListRow(icon: "checkmark.rectangle.stack", title: "Questions in the game",
                                  subtitle: "Approved and fixed questions · remove one")
                    }
                    .buttonStyle(.plain)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))

                    if let error = queue.errorMessage {
                        BTErrorText(message: error)
                    }

                    if queue.isLoading {
                        ProgressView().frame(maxWidth: .infinity).padding()
                    } else if queue.items.isEmpty && queue.errorMessage == nil {
                        emptyCard
                    } else {
                        section("Reported questions", items: queue.reports)
                        section("Submitted quizzes", items: queue.quizzes)
                    }

                    if let next = queue.items.first {
                        Button("Review next item") { openID = next.id }
                            .buttonStyle(BTPrimaryButtonStyle())
                    }

                    Text("Only approved questions are eligible for public matches. Rejected quizzes return to their author with your note.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
                .btReadableWidth()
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
        .navigationDestination(item: $openID) { id in
            if let item = queue.item(id) {
                ReviewDraftView(item: item)
            } else {
                Text("This item was already reviewed.")
                    .foregroundStyle(Color.btMuted)
            }
        }
        .onAppear { queue.startListening() }
        .onDisappear { if openID == nil { queue.stopListening() } }
    }

    // MARK: Pieces

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("REVIEW QUEUE")
                .font(.caption).bold()
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.75))
            Text(queue.items.count == 1 ? "1 item to review" : "\(queue.items.count) items to review")
                .font(.title2).bold()
                .foregroundStyle(.white)
            Text("\(queue.reports.count) reported · \(queue.quizzes.count) quiz\(queue.quizzes.count == 1 ? "" : "zes") · oldest first")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient.btHero)
        )
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("All caught up", systemImage: "checkmark.seal")
                .font(.headline)
                .foregroundStyle(Color.btPrimary)
            Text("New reports and quiz submissions will appear here.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.btSurface))
    }

    @ViewBuilder
    private func section(_ title: String, items: [ReviewItem]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.btInk)
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    itemCard(item, number: index + 1)
                }
            }
        }
    }

    private func itemCard(_ item: ReviewItem, number: Int) -> some View {
        Button { openID = item.id } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(format: "%02d", number))
                        .font(.footnote.bold())
                        .foregroundStyle(item.kind == .report ? Color.bpRoseText : Color.btPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(item.kind == .report ? Color.bpRose : Color.btCardTint))
                    // Long titles wrap to two lines and end with "…" instead of being clipped.
                    Text(item.title)
                        .bold()
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(Color.btInk)
                }
                Text(item.kindLabel + " · " + item.metaLine)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
                Text("From \(item.submitterName)")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
                Text("Review →")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                    .padding(.top, 2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.btSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.btPrimary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { AdminQueueView() }
        .previewEnvironment()
}
