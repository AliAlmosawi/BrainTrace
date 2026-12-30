//
//  HandleService.swift
//  BrainTrace
//
//  Feature 1 · Account Setup (Sayed Ali) – unique handles.
//  Each taken handle is a Firestore document handles/{handle} = { uid, handle, updatedAt },
//  where {handle} is the lowercase handle without "@". Firestore rules let a player
//  create a free handle and change/delete only their own, so two players can't
//  end up with the same one even if they tap at the same moment.
//  (Idea adapted from team code; rewritten to fit this project.)
//
//  Players who skip the handle still get one: ensureHandle(for:) reserves one made
//  from their email (e.g. "@sayed", or "@sayed42" if that's taken), so every player
//  has a unique handle and shows up in the admin player list.
//
//  If the "handles" rule isn't in the Firebase console yet, or the device is offline,
//  the app falls back to the old behaviour (format check only) instead of blocking sign-up.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

enum HandleAvailability: Equatable {
    case available, taken
    case unknown        // offline, previews, or the Firestore rule is missing
}

enum HandleError: LocalizedError {
    case taken(String)

    var errorDescription: String? {
        switch self {
        case .taken(let handle): "\(handle) was just taken. Try another one."
        }
    }
}

enum HandleService {
    private static var handles: CollectionReference { Firestore.firestore().collection("handles") }

    /// "@Sayed.Ali" → "sayed.ali" (the document ID).
    static func key(_ handle: String) -> String {
        var body = handle.trimmingCharacters(in: .whitespaces).lowercased()
        if body.hasPrefix("@") { body.removeFirst() }
        return body
    }

    private static var uid: String? {
        guard FirebaseApp.app() != nil else { return nil }
        return Auth.auth().currentUser?.uid
    }

    /// Free, already this player's, or taken by someone else.
    static func availability(of handle: String) async -> HandleAvailability {
        guard HandleRules.isValid(handle), let uid else { return .unknown }
        do {
            let document = try await handles.document(key(handle)).getDocument()
            guard document.exists else { return .available }
            return document.data()?["uid"] as? String == uid ? .available : .taken
        } catch {
            return .unknown
        }
    }

    /// The account that owns `handle`, or nil if nobody does (or it can't be checked).
    /// Used to add friends by handle (Feature 11).
    static func owner(of handle: String) async -> String? {
        guard HandleRules.isValid(handle), uid != nil else { return nil }
        let document = try? await handles.document(key(handle)).getDocument()
        return document?.data()?["uid"] as? String
    }

    /// Reserves `handle` for this player and frees any handle they had before.
    /// Throws `HandleError.taken` only when someone else owns it; any other problem
    /// (offline, rule missing) is ignored so the player can carry on.
    static func claim(_ handle: String) async throws {
        guard HandleRules.isValid(handle), let uid else { return }
        let id = key(handle)

        if await availability(of: handle) == .taken {
            throw HandleError.taken(HandleRules.normalized(handle))
        }
        do {
            try await handles.document(id).setData([
                "uid": uid,
                "handle": HandleRules.normalized(handle),
                "updatedAt": FieldValue.serverTimestamp()
            ])
        } catch {
            // The rules refuse to overwrite another player's handle. If the check above said it
            // was free, someone grabbed it in between; otherwise the rule is simply missing.
            if await availability(of: handle) == .taken {
                throw HandleError.taken(HandleRules.normalized(handle))
            }
            return
        }
        await releaseHandles(except: id)
    }

    /// Gives a player with no handle a unique one made from their email and saves it.
    /// Does nothing if they already have one, or if Firestore can't be reached
    /// (they keep the email-based fallback and it's tried again next time).
    static func ensureHandle(for player: PlayerStore) async {
        guard player.userID != nil, player.userID == uid else { return }

        // A handle saved before the "handles" rule existed was never reserved: reserve it now.
        // If someone else got it first, this player gets a new one below (they can change it).
        let current = player.settings.handle.trimmingCharacters(in: .whitespaces)
        if !current.isEmpty, HandleRules.isValid(current) {
            if await owner(of: current) == uid { return }   // already reserved
            switch await availability(of: current) {
            case .available:
                try? await claim(current)
                return
            case .unknown:
                return
            case .taken:
                player.settings.handle = ""
            }
        } else if !current.isEmpty {
            player.settings.handle = ""     // an old handle that breaks today's rules can't be found
        }

        let base = automaticBase(from: player.email)
        let candidates = [base] + (0..<4).map { _ in base + String(Int.random(in: 10...9999)) }
        for candidate in candidates {
            switch await availability(of: candidate) {
            case .unknown:
                return
            case .taken:
                continue
            case .available:
                do {
                    try await claim(candidate)
                } catch {
                    continue            // someone grabbed it in between
                }
                // Only save if the player didn't pick their own handle meanwhile.
                if player.settings.handle.isEmpty, player.userID == uid {
                    player.settings.handle = HandleRules.normalized(candidate)
                }
                return
            }
        }
    }

    /// "Sayed.Ali+test@uni.edu" → "sayed.ali" (valid handle characters, 3–16 long).
    private static func automaticBase(from email: String?) -> String {
        let local = email?.split(separator: "@").first.map(String.init) ?? ""
        let body = String(local.lowercased()
            .filter { ($0.isLetter || $0.isNumber || $0 == "." || $0 == "_") && $0.isASCII }
            .prefix(16))
        return body.count >= 3 ? body : "player"
    }

    /// Frees every handle this player holds (used when they clear their handle).
    static func releaseAll() async {
        await releaseHandles(except: nil)
    }

    private static func releaseHandles(except keep: String?) async {
        guard let uid else { return }
        guard let snapshot = try? await handles.whereField("uid", isEqualTo: uid).getDocuments() else { return }
        for document in snapshot.documents where document.documentID != keep {
            try? await document.reference.delete()
        }
    }
}
