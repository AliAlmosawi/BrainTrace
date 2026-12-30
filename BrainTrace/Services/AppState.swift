//
//  AppState.swift
//  BrainTrace
//
//  Which way the app was started: a real user session ("Normal run") or the
//  developer Testing dashboard. Chosen on the startup screen every launch.
//

import Foundation
import Observation

enum AppMode {
    case normal
    case testing
}

@Observable
final class AppState {
    /// `nil` while the startup screen is showing.
    /// Security: release builds have no Testing mode, so they skip the startup screen.
    #if DEBUG
    var mode: AppMode?
    #else
    var mode: AppMode? = .normal
    #endif

    /// Set by the dashboard's "Join room" button; Play puts the cursor in the room-code box.
    var focusRoomCode = false

    /// Set by the dashboard's Quick play card; Play starts matching straight away.
    var startQuickPlay = false

    /// Single place that decides whether admin-only UI is visible.
    ///
    /// - Normal run: only real Firebase accounts that carry the `admin` claim.
    /// - Testing mode: still needs a signed-in account; the demo Player/Admin
    ///   switch (which is explicit and visible on the Testing dashboard) may
    ///   additionally turn the admin view on. It never bypasses sign-in.
    func isAdmin(auth: AuthService, demo: DemoSession) -> Bool {
        switch mode {
        case .normal: auth.isAdmin
        // Security: the demo switch only works in test (Debug) builds. Real admin
        // rights must still be enforced by the Firestore rules on the server.
        #if DEBUG
        case .testing: auth.isSignedIn && (auth.isAdmin || demo.isAdmin)
        #else
        case .testing: auth.isAdmin
        #endif
        case nil: false
        }
    }
}
