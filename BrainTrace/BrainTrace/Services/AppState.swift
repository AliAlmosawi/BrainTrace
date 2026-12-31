//
//  AppState.swift
//  BrainTrace
//
//  Small things the tabs tell each other.
//

import Foundation
import Observation

@Observable
final class AppState {
    /// Set by the dashboard's "Join room" button; Play puts the cursor in the room-code box.
    var focusRoomCode = false

    /// Set by the dashboard's Quick play tile; Play starts matching straight away.
    var startQuickPlay = false
}
