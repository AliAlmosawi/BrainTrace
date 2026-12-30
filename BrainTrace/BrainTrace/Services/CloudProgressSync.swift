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
            // The same match can differ only when a tournament win was settled later:
            // keep the settled (won) copy so the win is never undone by an older phone.
            if let existing = byID[match.id], existing.won || !match.won { continue }
            byID[match.id] = match
        }
        let matches = sorted(Array(byID.values))

        let settingsSource = isNewer(b.settingsSavedAt, than: a.settingsSavedAt) ? b : a
        let showcaseSource = isNewer(b.showcaseSavedAt, than: a.showcaseSavedAt) ? b : a
        let quizSource = isNewer(b.quizzesSavedAt, than: a.quizzesSavedAt) ? b : a
        let friendSource = isNewer(b.friendsSavedAt, than: a.friendsSavedAt) ? b : a
        let learningSource = isNewer(b.learningSavedAt, than: a.learningSavedAt) ? b : a

        return CloudProgress(settings: settingsSource.settings,
                             settingsSavedAt: settingsSource.settingsSavedAt,
                             matches: matches,
                             showcase: showcaseSource.showcase ?? a.showcase ?? b.showcase,
                             showcaseSavedAt: showcaseSource.showcaseSavedAt,
                             quizzes: quizSource.quizzes ?? a.quizzes ?? b.quizzes,
                             quizzesSavedAt: quizSource.quizzesSavedAt,
                             friends: friendSource.friends ?? a.friends ?? b.friends,
                             friendsSavedAt: friendSource.friendsSavedAt,
                             learning: learningSource.learning ?? a.learning ?? b.learning,
                             learningSavedAt: learningSource.learningSavedAt)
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
            upload(local)
            return
        }

        let merged = CloudProgress.merge(local, cloud)
        if merged != local {
            store.apply(merged)               // matches or settings from another phone
        }
        if merged != cloud {
            upload(merged)                    // this phone had something the cloud didn't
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
            guard let self, !Task.isCancelled, let store = self.store else { return }
            self.upload(store.cloudProgress)
        }
    }

    private func upload(_ progress: CloudProgress) {
        guard let document,
              let data = try? JSONEncoder().encode(progress),
              let json = String(data: data, encoding: .utf8) else { return }
        store?.cloudStatus = .syncing
        let userID = self.userID
        document.setData(["json": json, "updatedAt": FieldValue.serverTimestamp()]) { [weak self] error in
            MainActor.assumeIsolated {
                guard let self, self.userID == userID, let store = self.store else { return }
                store.cloudStatus = error.map { .unavailable(Self.describe($0)) } ?? .synced(Date())
            }
        }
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
