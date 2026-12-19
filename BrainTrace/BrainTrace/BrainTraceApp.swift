//
//  BrainTraceApp.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 23/11/2026.
//

import SwiftUI
import FirebaseCore
import FirebaseAppCheck

class AppDelegate: NSObject, UIApplicationDelegate {
  func application(_ application: UIApplication,
                   didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
    FirebaseApp.configure()
    return true
  }
}

@main
struct BrainTraceApp: App {
    
    init() {
        let providerFactory = AppCheckDebugProviderFactory()
        AppCheck.setAppCheckProviderFactory(providerFactory)
      }
    
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @State private var auth = AuthService()   // shared auth state for the whole app
    @State private var appState = AppState() // Normal run vs Testing mode
    @State private var tournaments = TournamentStore()   // no sample data: admins create tournaments
    @State private var player = PlayerStore.shared        // the signed-in player's own progress
    @State private var demoSession = DemoSession()   // DEMO ONLY: Player/Admin switch

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(auth)
                .environment(appState)
                .environment(tournaments)
                .environment(player)
                .environment(demoSession)
        }
    }
}
