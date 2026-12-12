//
//  BrainTraceApp.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 23/11/2026.
//

import SwiftUI
import FirebaseCore
import FirebaseAppCheck
import Combine

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        return true
    }
}

@main
struct BrainTraceApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    // NEW: local tournament data and the demo Player/Admin switch
    @StateObject private var store = TournamentStore(seed: Tournament.demoSamples())
    @StateObject private var session = DemoSession()

    init() {
        let providerFactory = AppCheckDebugProviderFactory()
        AppCheck.setAppCheckProviderFactory(providerFactory)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)      // NEW
                .environmentObject(session)    // NEW
        }
    }
}
