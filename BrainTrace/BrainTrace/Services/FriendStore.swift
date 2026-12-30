//
//  FriendStore.swift
//  BrainTrace
//
//  Feature 11 · Player Profile, Analytics & Rankings (Huzaifa) – the "Friends" rankings.
//  A player adds friends by their unique handle (Feature 1 handles/ in Firestore gives
//  the friend's account). Friends are ranked with their online season points
//  (LeaderboardFeed). The list is saved on this device per account, like PlayerStore,
//  and follows the account to other phones through Cloud Progress Sync (A4).
//

import Foundation
import Observation

struct Friend: Codable, Hashable, Identifiable {
    let id: String          // the friend's Firebase uid
    let handle: String      // "@ari.kim"
}

enum FriendError: LocalizedError {
    case invalid, notFound, yourself, already, offline

    var errorDescription: String? {
        switch self {
        case .invalid:  "Handles are \(HandleRules.rule)"
        case .notFound: "No player has that handle. Check the spelling."
        case .yourself: "That's your own handle."
        case .already:  "They're already in your friends."
        case .offline:  "Can't look up handles right now. Check your connection and try again."
        }
    }
}

@Observable
final class FriendStore {
    static let shared = FriendStore()

    private(set) var friends: [Friend] = []
    /// A4: when the list last changed (the newest list wins between phones).
    @ObservationIgnored private(set) var savedAt: Date?
    @ObservationIgnored private var userID: String?
    private static let keyPrefix = "braintrace.friends."

    private init() {}

    var friendIDs: Set<String> { Set(friends.map(\.id)) }

    /// Called whenever the Firebase account changes (from RootView).
    func switchUser(id: String?) {
        guard id != userID else { return }
        userID = id
        friends = []
        savedAt = nil
        guard let id, let data = UserDefaults.standard.data(forKey: Self.keyPrefix + id),
              let saved = try? JSONDecoder().decode([Friend].self, from: data) else { return }
        friends = saved
        savedAt = UserDefaults.standard.object(forKey: Self.keyPrefix + id + ".savedAt") as? Date
    }

    /// A4: a newer list arrived from another phone.
    func applyCloud(_ cloudFriends: [Friend], savedAt cloudSavedAt: Date?) {
        friends = cloudFriends
        savedAt = cloudSavedAt
        saveOnPhone()
    }

    /// Looks the handle up and adds that player.
    func add(handle typed: String) async throws {
        guard HandleRules.isValid(typed) else { throw FriendError.invalid }
        let handle = HandleRules.normalized(typed)
        if HandleService.key(handle) == HandleService.key(PlayerStore.shared.handle) { throw FriendError.yourself }
        guard let uid = await HandleService.owner(of: handle) else {
            throw await HandleService.availability(of: handle) == .unknown ? FriendError.offline : FriendError.notFound
        }
        guard uid != userID else { throw FriendError.yourself }
        guard !friendIDs.contains(uid) else { throw FriendError.already }
        friends.append(Friend(id: uid, handle: handle))
        save()
    }

    func remove(_ friend: Friend) {
        friends.removeAll { $0.id == friend.id }
        save()
    }

    private func save() {
        savedAt = Date()
        saveOnPhone()
        PlayerStore.shared.cloudDataChanged()
    }

    private func saveOnPhone() {
        guard let userID, let data = try? JSONEncoder().encode(friends) else { return }
        UserDefaults.standard.set(data, forKey: Self.keyPrefix + userID)
        UserDefaults.standard.set(savedAt, forKey: Self.keyPrefix + userID + ".savedAt")
    }
}
