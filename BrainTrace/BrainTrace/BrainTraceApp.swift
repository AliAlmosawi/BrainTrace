//
//  BrainTraceApp.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 23/11/2026.
//

import SwiftUI
import FirebaseCore
import FirebaseAppCheck
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
  func application(_ application: UIApplication,
                   didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
    FirebaseApp.configure()
    UNUserNotificationCenter.current().delegate = self
    return true
  }

  /// Show alerts as banners while the app is open, except tournament changes that
  /// already appear as the in-app pop-up (MainTabView), so the player isn't told twice.
  func userNotificationCenter(_ center: UNUserNotificationCenter,
                              willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
    if notification.request.content.userInfo[TournamentNotifier.hasPopUpKey] as? Bool == true { return [] }
    return [.banner, .list, .sound]
  }
}

@main
struct BrainTraceApp: App {
    
    init() {
        // Security: the debug provider (which uses a debug token) only in test builds;
        // release builds prove they are the real app with DeviceCheck.
        #if DEBUG
        let providerFactory: AppCheckProviderFactory = AppCheckDebugProviderFactory()
        #else
        let providerFactory: AppCheckProviderFactory = DeviceCheckProviderFactory()
        #endif
        AppCheck.setAppCheckProviderFactory(providerFactory)
      }
    
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @State private var auth = AuthService()   // shared auth state for the whole app
    @State private var appState = AppState() // Normal run vs Testing mode
    @State private var tournaments = TournamentStore()   // no sample data: admins create tournaments
    @State private var player = PlayerStore.shared        // the signed-in player's own progress
    @State private var demoSession = DemoSession()   // DEMO ONLY: Player/Admin switch
    @AppStorage(AppAppearance.storageKey) private var appearance = ""   // Settings → Appearance ("" = follow the phone)

    var body: some Scene {
        WindowGroup {
            RootView()
                .fontDesign(.rounded)   // the friendly rounded type from the chosen style
                .preferredColorScheme(AppAppearance.colorScheme(for: appearance))   // nil follows the phone
                .environment(auth)
                .environment(appState)
                .environment(tournaments)
                .environment(player)
                .environment(demoSession)
        }
    }
}
