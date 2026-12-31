//
//  LeaderboardService.swift
//  BrainTrace
//
//  Feature 11 · Player Profile, Analytics & Rankings (Huzaifa) – online rankings.
//  Each player publishes their own season points to Firestore, so the rankings
//  show every player on every phone (before, only accounts on the same phone).
//
//    leaderboard/{uid} = { name, levelTitle, allTime, monthly: { "2026-12": 340, ... }, updatedAt,
//                          profile: { level, streak, lastPlayed, matches, accuracy, avatar, badges } }
//  (friendAsks and friendDeclined in the same row belong to FriendStore.)
//  `profile` is what others see on the public profile. Never the email or real name.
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
    /// nil until the player has opened a version that shares it.
    var profile: PublicProfile? = nil

    func points(for period: RankingPeriod) -> Int {
        switch period {
        case .allTime: allTime
        case .thisMonth, .previousMonth:
            period.dateRange.start.map { monthly[LeaderboardService.monthKey($0)] ?? 0 } ?? 0
        }
    }
}

/// The part of a player's progress everyone may see.
struct PublicProfile {
    var level: Int
    var streak: Int
    var lastPlayed: Date?
    var matches: Int
    var accuracy: Int
    var avatar: AvatarStyle?
    var badges: [Achievement]

    /// Most badges sent along, rarest first.
    static let badgeLimit = 40

    /// The saved streak only counts while they played today or yesterday.
    func currentStreak(now: Date = Date()) -> Int {
        guard let lastPlayed,
              let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: now)),
              lastPlayed >= yesterday else { return 0 }
        return streak
    }

    var firestoreData: [String: Any] {
        var data: [String: Any] = [
            "level": level, "streak": streak, "matches": matches, "accuracy": accuracy,
            "badges": badges.prefix(Self.badgeLimit).map { badge in
                var item: [String: Any] = ["id": badge.id, "title": badge.title, "detail": badge.detail, "icon": badge.iconName]
                if let place = badge.place { item["place"] = place }
                return item
            }
        ]
        if let lastPlayed { data["lastPlayed"] = Timestamp(date: lastPlayed) }
        if let avatar, let text = AvatarCoding.encode(avatar) { data["avatar"] = text }
        return data
    }
}

extension PublicProfile {
    init?(data: [String: Any]?) {
        guard let data else { return nil }
        level = data["level"] as? Int ?? 1
        streak = data["streak"] as? Int ?? 0
        lastPlayed = (data["lastPlayed"] as? Timestamp)?.dateValue()
        matches = data["matches"] as? Int ?? 0
        accuracy = data["accuracy"] as? Int ?? 0
        avatar = (data["avatar"] as? String).flatMap { AvatarCoding.decode($0) }
        badges = (data["badges"] as? [[String: Any]] ?? []).compactMap { item in
            guard let id = item["id"] as? String, let title = item["title"] as? String else { return nil }
            return Achievement(id: id, title: title, detail: item["detail"] as? String ?? "",
                               iconName: item["icon"] as? String ?? "rosette", target: 1, progress: 1,
                               place: item["place"] as? Int)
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
        let row: [String: Any] = [
            "name": player.handle.isEmpty ? player.displayName : player.handle,
            "levelTitle": player.levelTitle,
            "allTime": player.seasonPoints(from: nil),
            "monthly": monthly,
            "profile": publicProfile(of: player).firestoreData,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        // Only these fields, so the friend requests in the same row stay.
        collection.document(uid).setData(row, mergeFields: Array(row.keys))
    }

    static func publicProfile(of player: PlayerStore) -> PublicProfile {
        PublicProfile(level: player.level, streak: player.streak, lastPlayed: player.matches.map(\.date).max(),
                      matches: player.matches.count, accuracy: player.accuracyPercent,
                      avatar: player.settings.avatar, badges: player.badgesByRarity)
    }

    @MainActor private static var waiting: Task<Void, Never>?

    /// After a new handle or avatar: waits a moment, so typing doesn't send every letter.
    static func publishSoon() {
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { publish() }
        }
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
                                              monthly: data["monthly"] as? [String: Int] ?? [:],
                                              profile: PublicProfile(data: data["profile"] as? [String: Any]))
                    }
                }
            }
    }
}
