//
//  FriendStore.swift
//  BrainTrace
//
//  Feature 11 · Player Profile, Analytics & Rankings (Huzaifa) – friends.
//  You ask a player by their unique handle or from their profile, and you're only friends
//  once they accept. Friends are ranked with their online season points (LeaderboardFeed).
//
//  Everything is kept in the players' own rows of the rankings, which only they can write:
//    leaderboard/{uid}.friendAsks     = { otherUid: { handle, at } }   players I want as a friend
//    leaderboard/{uid}.friendDeclined = { otherUid: at }               which of their asks I turned down
//  Two players are friends when each has asked the other: accepting means asking back. So
//  nobody can accept in someone else's name. `at` tells a new ask from one already declined.
//
//  The accepted friends are also kept on this phone, so the list shows while offline.
//

import Foundation
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

struct Friend: Codable, Hashable, Identifiable {
    let id: String          // the friend's Firebase uid
    let handle: String      // "@ari.kim"
}

struct FriendRequest: Identifiable, Hashable {
    let from: String
    let to: String
    let fromHandle: String
    let toHandle: String
    /// When it was sent, in milliseconds.
    let at: Int

    var id: String { from + "_" + to }
}

/// One entry of `friendAsks`.
private struct FriendAsk: Codable, Equatable {
    var handle: String
    var at: Int

    init(handle: String, at: Int) {
        self.handle = handle
        self.at = at
    }

    init?(_ value: Any?) {
        guard let data = value as? [String: Any], let at = data["at"] as? Int else { return nil }
        self.init(handle: data["handle"] as? String ?? "Player", at: at)
    }

    var data: [String: Any] { ["handle": handle, "at": at] }
}

/// Where you stand with another player.
enum FriendStatus: Equatable {
    case none
    case sent           // you asked, they haven't answered
    case received       // they asked you
    case friends
}

enum FriendError: LocalizedError {
    case invalid, notFound, yourself, already, waiting, offline, refused

    var errorDescription: String? {
        switch self {
        case .invalid:  "Handles are \(HandleRules.rule)"
        case .notFound: "No player has that handle. Check the spelling."
        case .yourself: "That's your own handle."
        case .already:  "They're already in your friends."
        case .waiting:  "You've already asked them. They need to accept first."
        case .offline:  "Can't reach the server right now. Check your connection and try again."
        case .refused:  "You can't send friend requests right now."
        }
    }
}

@Observable
final class FriendStore {
    static let shared = FriendStore()

    /// Players who accepted (or whose request you accepted).
    private(set) var friends: [Friend] = []
    /// Requests waiting for your answer.
    private(set) var incoming: [FriendRequest] = []
    /// Requests you sent that aren't answered yet.
    private(set) var sent: [FriendRequest] = []

    /// A4: when the list last changed (the newest list wins between phones).
    @ObservationIgnored private(set) var savedAt: Date?
    @ObservationIgnored private var userID: String?
    private static let keyPrefix = "braintrace.friends."

    /// Players you asked; nil until your own row has been read.
    @ObservationIgnored private var myAsks: [String: FriendAsk]?
    @ObservationIgnored private var myDeclined: [String: Int] = [:]
    /// Players who asked you; nil until Firestore has answered.
    @ObservationIgnored private var asksToMe: [String: FriendAsk]?
    /// Players who turned you down, with the ask they declined.
    @ObservationIgnored private var declinedMe: [String: Int] = [:]
    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private var isConverting = false

    private init() {}

    private static var rows: CollectionReference { Firestore.firestore().collection("leaderboard") }

    func status(with uid: String) -> FriendStatus {
        if friends.contains(where: { $0.id == uid }) { return .friends }
        if incoming.contains(where: { $0.from == uid }) { return .received }
        if sent.contains(where: { $0.to == uid }) { return .sent }
        return .none
    }

    // MARK: Account

    /// Called whenever the Firebase account changes (from RootView).
    func switchUser(id: String?) {
        guard id != userID else { return }
        stopListening()
        userID = id
        friends = []
        incoming = []
        sent = []
        savedAt = nil
        guard let id else { return }
        if let data = UserDefaults.standard.data(forKey: Self.keyPrefix + id),
           let saved = try? JSONDecoder().decode([Friend].self, from: data) {
            friends = saved
            savedAt = UserDefaults.standard.object(forKey: Self.keyPrefix + id + ".savedAt") as? Date
        }
        startListening()
    }

    /// Safe to call often: starts again if it stopped because of an error.
    func startListening() {
        guard listeners.isEmpty, let me = userID, FirebaseApp.app() != nil,
              Auth.auth().currentUser?.uid == me else { return }

        // Your own row: who you asked and turned down. Metadata changes too, or a row that hasn't
        // changed since the last launch would never be confirmed by the server.
        listeners.append(Self.rows.document(me).addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                guard let self, self.userID == me else { return }
                guard error == nil, let snapshot else { self.stopListening(); return }
                let data = snapshot.data() ?? [:]
                if let asks = data["friendAsks"] as? [String: Any] {
                    self.myAsks = asks.compactMapValues { FriendAsk($0) }
                    self.saveAsks()
                } else if snapshot.metadata.isFromCache {
                    return                              // not read from the server yet
                } else {
                    // The row was made again (e.g. after a suspension): put your asks back.
                    let saved = self.savedAsks()
                    self.myAsks = saved
                    for (uid, ask) in saved { self.write(["friendAsks": [uid: ask.data]]) }
                }
                self.myDeclined = (data["friendDeclined"] as? [String: Any] ?? [:]).compactMapValues { $0 as? Int }
                self.update()
            }
        })
        // Everyone who asked you.
        listeners.append(Self.rows.whereField(FieldPath(["friendAsks", me, "at"]), isGreaterThan: 0)
            .addSnapshotListener { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self, self.userID == me else { return }
                    guard error == nil, let snapshot else { self.stopListening(); return }
                    self.asksToMe = Dictionary(snapshot.documents.compactMap { row in
                        FriendAsk((row.data()["friendAsks"] as? [String: Any])?[me]).map { ask in
                            (row.documentID, FriendAsk(handle: row.data()["name"] as? String ?? "Player", at: ask.at))
                        }
                    }, uniquingKeysWith: { first, _ in first })
                    self.update()
                }
            })
        // Everyone who turned you down or removed you.
        listeners.append(Self.rows.whereField(FieldPath(["friendDeclined", me]), isGreaterThan: 0)
            .addSnapshotListener { [weak self] snapshot, error in
                MainActor.assumeIsolated {
                    guard let self, self.userID == me else { return }
                    guard error == nil, let snapshot else { self.stopListening(); return }
                    self.declinedMe = Dictionary(snapshot.documents.compactMap { row in
                        ((row.data()["friendDeclined"] as? [String: Any])?[me] as? Int).map { (row.documentID, $0) }
                    }, uniquingKeysWith: { first, _ in first })
                    self.update()
                }
            })
    }

    private func stopListening() {
        listeners.forEach { $0.remove() }
        listeners = []
        myAsks = nil
        asksToMe = nil
        myDeclined = [:]
        declinedMe = [:]
    }

    private func update() {
        guard let me = userID, let myAsks, let asksToMe else { return }
        // They declined or removed you: take your ask back, so you can ask again later.
        for (uid, ask) in myAsks where (declinedMe[uid] ?? 0) >= ask.at {
            write(["friendAsks": [uid: FieldValue.delete()]])
        }
        let open = myAsks.filter { (declinedMe[$0.key] ?? 0) < $0.value.at }
        let wanted = asksToMe.filter { (myDeclined[$0.key] ?? 0) < $0.value.at }

        incoming = wanted.filter { open[$0.key] == nil }
            .map { FriendRequest(from: $0.key, to: me, fromHandle: $0.value.handle, toHandle: PlayerStore.shared.handle, at: $0.value.at) }
            .sorted { $0.at < $1.at }
        sent = open.filter { wanted[$0.key] == nil }
            .map { FriendRequest(from: me, to: $0.key, fromHandle: PlayerStore.shared.handle, toHandle: $0.value.handle, at: $0.value.at) }
            .sorted { $0.at < $1.at }
        guard isConverted else { convertOldFriends(); return }

        let accepted = wanted.filter { open[$0.key] != nil }
            .map { Friend(id: $0.key, handle: $0.value.handle) }
            .sorted { ($0.handle.lowercased(), $0.id) < ($1.handle.lowercased(), $1.id) }
        guard accepted != friends else { return }
        friends = accepted
        savedAt = Date()
        saveOnPhone()
        PlayerStore.shared.cloudDataChanged()
    }

    /// Changes only the given parts of your own row.
    private func write(_ data: [String: Any]) {
        guard let me = userID, FirebaseApp.app() != nil else { return }
        Self.rows.document(me).setData(data, merge: true) { error in
            if let error { print("Friends not saved: \(error.localizedDescription)") }
        }
    }

    // MARK: Asking and answering

    /// Looks the handle up and asks that player. Returns true if you became friends at once,
    /// because they had already asked you.
    @discardableResult
    func add(handle typed: String) async throws -> Bool {
        guard HandleRules.isValid(typed) else { throw FriendError.invalid }
        let handle = HandleRules.normalized(typed)
        if HandleService.key(handle) == HandleService.key(PlayerStore.shared.handle) { throw FriendError.yourself }
        guard let uid = await HandleService.owner(of: handle) else {
            throw await HandleService.availability(of: handle) == .unknown ? FriendError.offline : FriendError.notFound
        }
        return try await ask(uid: uid, handle: handle)
    }

    @discardableResult
    func ask(uid: String, handle: String) async throws -> Bool {
        guard let me = userID, FirebaseApp.app() != nil else { throw FriendError.offline }
        guard uid != me else { throw FriendError.yourself }
        startListening()
        switch status(with: uid) {
        case .friends: throw FriendError.already
        case .sent: throw FriendError.waiting
        case .received:
            if let request = incoming.first(where: { $0.from == uid }) { accept(request) }
            return true
        case .none: break
        }
        do {
            try await send(to: uid, handle: handle, from: me)
        } catch {
            let code = FirestoreErrorCode.Code(rawValue: (error as NSError).code)
            print("Friend request refused: \(error.localizedDescription)")
            throw code == .permissionDenied ? FriendError.refused : FriendError.offline
        }
        return false
    }

    private func send(to uid: String, handle: String, from me: String) async throws {
        try await Self.rows.document(me).setData(["friendAsks": [uid: newAsk(uid, handle).data]], merge: true)
    }

    /// Always later than an ask they already declined, also if this phone's clock is behind.
    private func newAsk(_ uid: String, _ handle: String) -> FriendAsk {
        FriendAsk(handle: handle, at: max(Int(Date().timeIntervalSince1970 * 1000), (declinedMe[uid] ?? 0) + 1))
    }

    func accept(_ request: FriendRequest) {
        write(["friendAsks": [request.from: newAsk(request.from, request.fromHandle).data]])
    }

    /// Declines a request, or takes back one you sent.
    func delete(_ request: FriendRequest) {
        if request.from == userID {
            write(["friendAsks": [request.to: FieldValue.delete()]])
        } else {
            write(["friendDeclined": [request.from: request.at]])
        }
    }

    /// Ends the friendship on both sides.
    func remove(_ friend: Friend) {
        var changes: [String: Any] = ["friendAsks": [friend.id: FieldValue.delete()]]
        if let theirs = asksToMe?[friend.id] { changes["friendDeclined"] = [friend.id: theirs.at] }
        write(changes)
    }

    // MARK: Friends added before requests existed

    /// They were added without being asked, so each one now gets a request. Runs once per account and phone.
    private var isConverted: Bool {
        userID.map { UserDefaults.standard.bool(forKey: Self.keyPrefix + $0 + ".usesAsks") } ?? false
    }

    private func convertOldFriends() {
        guard !isConverting, let me = userID else { return }
        isConverting = true
        Task {
            defer { isConverting = false }
            await PlayerStore.shared.waitForCloud()          // the old list may still be on its way
            guard userID == me, let myAsks else { return }
            for friend in friends where myAsks[friend.id] == nil {
                do {
                    try await send(to: friend.id, handle: friend.handle, from: me)
                } catch {
                    return                              // tried again next time
                }
                guard userID == me else { return }
            }
            UserDefaults.standard.set(true, forKey: Self.keyPrefix + me + ".usesAsks")
            update()
        }
    }

    // MARK: Saving

    /// A4: a list arrived from another phone. Once requests are used, Firestore decides instead.
    func applyCloud(_ cloudFriends: [Friend], savedAt cloudSavedAt: Date?) {
        savedAt = cloudSavedAt
        if !isConverted || myAsks == nil || asksToMe == nil { friends = cloudFriends }
        saveOnPhone()
    }

    /// A copy of who you asked, in case your row has to be made again.
    private func saveAsks() {
        guard let userID, let data = try? JSONEncoder().encode(myAsks ?? [:]) else { return }
        UserDefaults.standard.set(data, forKey: Self.keyPrefix + userID + ".asks")
    }

    private func savedAsks() -> [String: FriendAsk] {
        userID.flatMap { UserDefaults.standard.data(forKey: Self.keyPrefix + $0 + ".asks") }
            .flatMap { try? JSONDecoder().decode([String: FriendAsk].self, from: $0) } ?? [:]
    }

    private func saveOnPhone() {
        guard let userID, let data = try? JSONEncoder().encode(friends) else { return }
        UserDefaults.standard.set(data, forKey: Self.keyPrefix + userID)
        UserDefaults.standard.set(savedAt, forKey: Self.keyPrefix + userID + ".savedAt")
    }
}
