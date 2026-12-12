//
//  MatchHistoryStore.swift
//  BrainTrace
//
//  Features #9 and #10
//  Author: Mujtaba Albeladi (202408648)
//
//  One shared list of finished matches for the running app.
//  Tie Breaker adds matches here; Achievements reads them, so a tie-breaker
//  win shows up in the player's progress straight away.
//  Sprint 3: replaced by Firestore (users/{uid}/matches).
//

import Foundation

final class MatchHistoryStore {
    static let shared = MatchHistoryStore()

    private(set) var records: [MatchRecord]

    private init() {
        records = AchievementService.sampleHistory(relativeTo: Date())
    }

    func add(_ record: MatchRecord) {
        records.append(record)
    }
}
