//
//  MatchDetailView.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//
//  Opens when a row in "Your recent trace" is tapped, so a past match can be
//  reviewed (prototype feedback: the trace rows did nothing when tapped).
//

import SwiftUI

struct MatchDetailView: View {
    let record: MatchRecord
    let entry: TraceEntry

    private var difficultyName: String {
        switch record.difficultyLevel {
        case 1: return "Easy"
        case 2: return "Medium"
        case 3: return "Hard"
        default: return "Expert"
        }
    }

    private var resultText: String {
        switch record.tieBreakerWon {
        case true?:  return "Won in a tie-breaker"
        case false?: return "Lost in a tie-breaker"
        case nil:
            // Integration: practice has no winner, and a shared first place isn't a loss.
            if record.sharedFirst == true { return "Shared first place" }
            switch record.mode {
            case .botPractice: return "Practice round"
            case .tournament:  return record.won ? "Won the tournament" : "Tournament finished"
            case .room:
                // Your own quiz has no winner, and the others may still be playing.
                if record.unranked == true { return "Unranked match" }
                if record.won { return "Won" }
                if let id = PlayerStore.shared.userID, RoomSettler.isWaiting(for: record.id, userID: id) {
                    return "Others are still playing"
                }
                return "Lost"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(ProgressCalculator.dayLabel(for: record.date)) · \(record.mode.rawValue)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AchievementTheme.accent)
                    Text("\(record.subjectName) match")
                        .font(.largeTitle.weight(.bold))
                    Text(resultText)
                        .font(.headline)
                        .foregroundStyle(record.won ? AchievementTheme.teal : .secondary)
                }

                // Score
                VStack(spacing: 6) {
                    Text("\(record.questionsCorrect)/\(record.questionsTotal)")
                        .font(.system(size: 44, weight: .semibold, design: .rounded))
                    Text("\(Int((record.accuracy * 100).rounded()))% correct · \(difficultyName)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 20))

                // What the match did to progress
                VStack(spacing: 0) {
                    if record.customSubject == nil {
                        detailRow("\(record.subject.rawValue) mastery",
                                  value: "\(entry.masteryBefore) → \(entry.masteryAfter)",
                                  change: entry.masteryChange)
                        Divider()
                    }
                    detailRow("XP earned", value: "+\(ProgressCalculator.experience(for: record))", change: nil)
                    Divider()
                    detailRow("70% right on Hard or Expert", value: record.isHighTierSolve ? "Yes" : "No", change: nil)
                    if record.wentToTieBreaker {
                        Divider()
                        detailRow("Tie-breaker", value: record.tieBreakerWon == true ? "Won" : "Lost", change: nil)
                    }
                }
                .background(AchievementTheme.card, in: RoundedRectangle(cornerRadius: 20))

                Text(record.unranked == true && record.mode == .tournament
                     ? "This tournament counts towards your streak and its badge, but not towards XP or mastery."
                     : record.unranked == true
                     ? "Player-made quizzes only count towards your streak, because the author knows the answers."
                     : "Mastery combines difficulty-weighted accuracy (70%) with consistency (30%). It builds up over your first matches, and harder questions take it further.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .btReadableWidth()
            .padding(20)
        }
        .background(AchievementTheme.background.ignoresSafeArea())
        .navigationTitle("Match")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detailRow(_ title: String, value: String, change: Int?) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
            if let change {
                Text(change >= 0 ? "+\(change)" : "\(change)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(change >= 0 ? AchievementTheme.teal : Color.btDanger)
            }
        }
        .padding(16)
    }
}
