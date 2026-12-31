//
//  LeaderboardService.swift
//  BrainTrace
//
//  Feature 11 · Player Profile, Analytics & Rankings (Huzaifa) – online rankings.
//  Each player publishes their own season points to Firestore, so the rankings
//  show every player on every phone (before, only accounts on the same phone).
//
//    leaderboard/{uid} = { name, levelTitle, allTime, monthly: { "2026-12": 340, ... }, updatedAt }
//
//  Points are worked out the same way as before (PlayerStore.seasonPoints: ranked
//  matches only, practice never counts). A player can only write their own document.
//

import Foundation
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// One other player's standing, as read from Firestore.
struct RemoteStanding: Identifiable {
    let id: String          // uid
    let name: String
    let levelTitle: String
    let allTime: Int
    let monthly: [String: Int]

    func points(for period: RankingPeriod) -> Int {
        switch period {
        case .allTime: allTime
        case .thisMonth, .previousMonth:
            period.dateRange.start.map { monthly[LeaderboardService.monthKey($0)] ?? 0 } ?? 0
        }
    }
}

enum LeaderboardService {
    private static var collection: CollectionReference { Firestore.firestore().collection("leaderboard") }

    /// Seasons are the same months for everyone, also on a phone set to another calendar (e.g. Hijri).
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    /// "December"
    static func monthName(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(calendar: calendar).month(.wide))
    }

    /// "2026-12"
    static func monthKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    /// Sends the signed-in player's current points. Safe to call often; failures
    /// (offline, rule missing) are ignored and the next call tries again.
    static func publish(_ player: PlayerStore = .shared) {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid,
              player.userID == uid else { return }

        var monthly: [String: Int] = [:]
        for record in player.matches where record.isRanked {
            monthly[monthKey(record.date), default: 0] += ProgressCalculator.experience(for: record)
        }
        collection.document(uid).setData([
            "name": player.handle.isEmpty ? player.displayName : player.handle,
            "levelTitle": player.levelTitle,
            "allTime": player.seasonPoints(from: nil),
            "monthly": monthly,
            "updatedAt": FieldValue.serverTimestamp()
        ])
    }
}

/// Live list of every player's standing.
@Observable
final class LeaderboardFeed {
    static let shared = LeaderboardFeed()

    private(set) var standings: [RemoteStanding] = []
    /// true once Firestore answered; until then (or if the rule is missing) rankings
    /// fall back to the accounts saved on this phone.
    private(set) var isLive = false
    @ObservationIgnored private var listener: ListenerRegistration?

    func startListening() {
        guard listener == nil, FirebaseApp.app() != nil else { return }
        listener = Firestore.firestore().collection("leaderboard")
            .addSnapshotListener { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    guard error == nil, let snapshot else {
                        self.isLive = false
                        self.listener?.remove()
                        self.listener = nil      // try again next time Rankings opens
                        return
                    }
                    self.isLive = true
                    self.standings = snapshot.documents.map { document in
                        let data = document.data()
                        return RemoteStanding(id: document.documentID,
                                              name: data["name"] as? String ?? "Player",
                                              levelTitle: data["levelTitle"] as? String ?? "",
                                              allTime: data["allTime"] as? Int ?? 0,
                                              monthly: data["monthly"] as? [String: Int] ?? [:])
                    }
                }
            }
    }
}
