//
//  CloudProgressSync.swift
//  BrainTrace
//
//  Additional feature A4 · Cloud Progress Sync (Sayed Ali).
//  Keeps the signed-in player's progress in Firestore, so it follows the account
//  to any phone instead of living on one device:
//
//    progress/{uid} = { json: <CloudProgress>, updatedAt }   (each player reads and writes only their own)
//
//  The phone copy (PlayerStore) still works offline. Whenever the cloud copy
//  arrives or changes, the two are merged:
//    • matches: every match from both copies, once each (matched by id)
//    • profile settings, badge showcase, quizzes (Feature 12), friends (Feature 11)
//      and practice skill scores (Feature 7):
//      whichever list was changed most recently
//  Firestore rule needed:
//    match /progress/{uid} { allow read, write: if request.auth != null && request.auth.uid == uid; }
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// Everything about a player's progress that is shared between their phones.
struct CloudProgress: Codable, Equatable {
    var settings: PlayerSettings
    var settingsSavedAt: Date?
    var matches: [MatchRecord]
    var showcase: [String]?
    var showcaseSavedAt: Date?
    /// Feature 12: the player's own quizzes.
    var quizzes: [QuizDraft]? = nil
    var quizzesSavedAt: Date? = nil
    /// Feature 11: the player's friends.
    var friends: [Friend]? = nil
    var friendsSavedAt: Date? = nil
    /// Feature 7: skill scores and practice question memory.
    var learning: LearningProfile? = nil
    var learningSavedAt: Date? = nil

    /// Combines two copies without losing anything (see the top of the file).
    static func merge(_ a: CloudProgress, _ b: CloudProgress) -> CloudProgress {
        var byID: [UUID: MatchRecord] = [:]
        for match in a.matches + b.matches {
            byID[match.id] = byID[match.id].map { settled($0, match) } ?? match
        }

        let settings = newest(a.settings, a.settingsSavedAt, b.settings, b.settingsSavedAt)
        let showcase = newest(a.showcase, a.showcaseSavedAt, b.showcase, b.showcaseSavedAt)
        let quizzes = newest(a.quizzes, a.quizzesSavedAt, b.quizzes, b.quizzesSavedAt)
        let friends = newest(a.friends, a.friendsSavedAt, b.friends, b.friendsSavedAt)
        let learning = newest(a.learning, a.learningSavedAt, b.learning, b.learningSavedAt)

        return CloudProgress(settings: settings.value ?? a.settings,
                             settingsSavedAt: settings.savedAt,
                             matches: sorted(Array(byID.values)),
                             showcase: showcase.value,
                             showcaseSavedAt: showcase.savedAt,
                             quizzes: quizzes.value,
                             quizzesSavedAt: quizzes.savedAt,
                             friends: friends.value,
                             friendsSavedAt: friends.savedAt,
                             learning: learning.value,
                             learningSavedAt: learning.savedAt)
    }

    /// Two copies of one match can differ when its result was settled later: the settled copy
    /// (won, then shared) is kept, so an older phone never undoes it.
    private static func settled(_ a: MatchRecord, _ b: MatchRecord) -> MatchRecord {
        if a == b { return a }
        if a.won != b.won { return a.won ? a : b }
        if (a.tournamentPlace == nil) != (b.tournamentPlace == nil) { return a.tournamentPlace != nil ? a : b }
        if (a.sharedFirst == true) != (b.sharedFirst == true) { return a.sharedFirst == true ? a : b }
        return fingerprint(a) >= fingerprint(b) ? a : b
    }

    /// The copy that changed last. With equal dates (or none) every phone has to pick the same
    /// one: if each kept its own, two phones would overwrite each other forever.
    private static func newest<Value: Encodable & Equatable>(_ a: Value?, _ aDate: Date?, _ b: Value?, _ bDate: Date?)
        -> (value: Value?, savedAt: Date?) {
        if isNewer(bDate, than: aDate) { return (b ?? a, bDate) }
        if isNewer(aDate, than: bDate) { return (a ?? b, aDate) }
        guard let a else { return (b, bDate) }
        guard let b, a != b else { return (a, aDate) }
        return fingerprint(a) >= fingerprint(b) ? (a, aDate) : (b, bDate)
    }

    /// The same text for the same content on every phone.
    private static func fingerprint(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    /// Oldest first, in the same order on every phone.
    static func sorted(_ matches: [MatchRecord]) -> [MatchRecord] {
        matches.sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }
    }

    /// A date beats no date; otherwise the later one wins.
    private static func isNewer(_ date: Date?, than other: Date?) -> Bool {
        switch (date, other) {
        case (let date?, let other?): return date > other
        case (.some, nil):            return true
        default:                      return false
        }
    }
}

/// What Settings shows about the sync.
enum CloudSyncStatus: Equatable {
    case off                    // signed out, or Firebase isn't set up
    case syncing
    case synced(Date)
    case unavailable(String)    // offline, or the Firestore rule is missing

    var text: String {
        switch self {
        case .off:
            return "Sign in to keep your progress in the cloud."
        case .syncing:
            return "Syncing…"
        case .synced(let date):
            return "Up to date · " + date.formatted(date: .omitted, time: .shortened)
        case .unavailable(let reason):
            return "Saved on this phone only · " + reason
        }
    }
}

/// Follows one account's progress document and uploads changes. Owned by PlayerStore.
final class CloudProgressSync {
    private weak var store: PlayerStore?
    private var listener: ListenerRegistration?
    private var uploadTask: Task<Void, Never>?
    private var userID: String?

    init(store: PlayerStore) {
        self.store = store
    }

    private var document: DocumentReference? {
        guard let userID, FirebaseApp.app() != nil else { return nil }
        return Firestore.firestore().collection("progress").document(userID)
    }

    // MARK: Following the cloud copy

    /// Starts following the signed-in account. Pass nil when signed out.
    func start(userID: String?) {
        stop()
        guard let userID, FirebaseApp.app() != nil,
              Auth.auth().currentUser?.uid == userID else {
            store?.cloudStatus = .off
            return
        }
        self.userID = userID
        store?.cloudStatus = .syncing
        // Firestore calls this on the main queue.
        listener = document?.addSnapshotListener { [weak self] snapshot, error in
            MainActor.assumeIsolated {
                self?.received(snapshot: snapshot, error: error, for: userID)
            }
        }
    }

    func stop() {
        listener?.remove()
        listener = nil
        uploadTask?.cancel()
        uploadTask = nil
        userID = nil
    }

    private func received(snapshot: DocumentSnapshot?, error: Error?, for userID: String) {
        guard let store, userID == self.userID, store.userID == userID else { return }
        if let error {
            store.cloudStatus = .unavailable(Self.describe(error))
            return
        }
        guard let snapshot else { return }

        let local = store.cloudProgress
        if let json = snapshot.data()?["json"] as? String,
           (try? JSONDecoder().decode(CloudProgress.self, from: Data(json.utf8))) == nil {
            // There is a cloud copy this version can't read: never overwrite it.
            store.cloudStatus = .unavailable("Update the app to sync.")
            return
        }
        guard let json = snapshot.data()?["json"] as? String,
              let cloud = try? JSONDecoder().decode(CloudProgress.self, from: Data(json.utf8)) else {
            // Offline, "no document" may only mean nothing is cached. Uploading now could
            // overwrite another phone's progress, so wait for the server's answer.
            guard !snapshot.metadata.isFromCache else {
                store.cloudStatus = .unavailable("No internet connection.")
                return
            }
            // Nothing online yet (first sign-in after this update): upload what the phone has.
            upload()
            return
        }

        let merged = CloudProgress.merge(local, cloud)
        if merged != local {
            store.apply(merged)               // matches or settings from another phone
        }
        if merged != cloud {
            upload()                          // this phone had something the cloud didn't
        } else {
            store.cloudStatus = .synced(Date())
        }
    }

    // MARK: Uploading

    /// Uploads a moment after the last change, so typing a name doesn't send every letter.
    func scheduleUpload() {
        guard userID != nil else { return }
        uploadTask?.cancel()
        uploadTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await self?.send()
        }
    }

    private func upload() {
        uploadTask?.cancel()
        uploadTask = Task { [weak self] in await self?.send() }
    }

    /// Combines this phone's progress with the newest copy on the server and saves the result,
    /// but only if nobody changed that copy meanwhile. A plain write could replace another
    /// phone's matches, for example after playing offline or right after signing in.
    private func send() async {
        guard let document, let store, let userID else { return }
        store.cloudStatus = .syncing
        while !Task.isCancelled, self.userID == userID, store.userID == userID {
            do {
                let before = try await document.getDocument(source: .server).data()?["json"] as? String
                guard !Task.isCancelled, self.userID == userID, store.userID == userID else { return }

                var progress = store.cloudProgress
                var needsSaving = true
                if let before {
                    guard let cloud = try? JSONDecoder().decode(CloudProgress.self, from: Data(before.utf8)) else {
                        store.cloudStatus = .unavailable("Update the app to sync.")
                        return
                    }
                    progress = CloudProgress.merge(progress, cloud)
                    needsSaving = progress != cloud
                }

                if needsSaving {
                    let json = String(decoding: try JSONEncoder().encode(progress), as: UTF8.self)
                    // Runs off the main thread, so it only uses the values prepared above.
                    let saved = try await Firestore.firestore().runTransaction { transaction, errorPointer in
                        do {
                            let now = try transaction.getDocument(document).data()?["json"] as? String
                            guard now == before else { return false }      // another phone was first
                            transaction.setData(["json": json, "updatedAt": FieldValue.serverTimestamp()],
                                                forDocument: document)
                            return true
                        } catch {
                            errorPointer?.pointee = error as NSError
                            return nil
                        }
                    } as? Bool ?? false
                    guard saved else { continue }      // combine again with the newer copy
                }

                guard !Task.isCancelled, self.userID == userID, store.userID == userID else { return }
                // Something may have changed here while saving: the newest still wins.
                let merged = CloudProgress.merge(store.cloudProgress, progress)
                if merged != store.cloudProgress { store.apply(merged) }
                store.cloudStatus = .synced(Date())
                return
            } catch {
                guard !Task.isCancelled, self.userID == userID else { return }
                store.cloudStatus = .unavailable(Self.describe(error))
                guard Self.isOffline(error) else { return }
                try? await Task.sleep(for: .seconds(15))      // then try again
            }
        }
    }

    private static func isOffline(_ error: Error) -> Bool {
        let nsError = error as NSError
        guard nsError.domain == FirestoreErrorDomain else { return false }
        return [.unavailable, .deadlineExceeded].contains(FirestoreErrorCode.Code(rawValue: nsError.code))
    }

    private static func describe(_ error: Error) -> String {
        let nsError = error as NSError
        guard nsError.domain == FirestoreErrorDomain else { return "Try again later." }
        switch FirestoreErrorCode.Code(rawValue: nsError.code) {
        case .permissionDenied:            return "Cloud sync isn't switched on yet (Firestore rule)."
        case .unavailable, .deadlineExceeded: return "No internet connection."
        default:                           return "Try again later."
        }
    }
}
