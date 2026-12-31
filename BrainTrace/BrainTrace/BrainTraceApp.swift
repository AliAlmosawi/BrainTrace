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
        Self.keepDebugToken()
        let providerFactory: AppCheckProviderFactory = AppCheckDebugProviderFactory()
        #else
        let providerFactory: AppCheckProviderFactory = DeviceCheckProviderFactory()
        #endif
        AppCheck.setAppCheckProviderFactory(providerFactory)
      }

    #if DEBUG
    /// Xcode only passes the approved App Check token (from the shared scheme) when the app is
    /// started with Run. It's remembered here, so opening the app from its icon works too;
    /// otherwise Firebase would make up a new token and refuse the AI, rooms and sync.
    private static func keepDebugToken() {
        let name = "AppCheckDebugToken", key = "braintrace.appCheckDebugToken"
        if let token = ProcessInfo.processInfo.environment[name], !token.isEmpty {
            UserDefaults.standard.set(token, forKey: key)
        } else if let token = UserDefaults.standard.string(forKey: key) {
            setenv(name, token, 1)
        }
    }
    #endif
    
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @State private var auth = AuthService()   // shared auth state for the whole app
    @State private var appState = AppState()
    @State private var tournaments = TournamentStore()   // no sample data: admins create tournaments
    @State private var player = PlayerStore.shared        // the signed-in player's own progress
    @AppStorage(AppAppearance.storageKey) private var appearance = ""   // Settings → Appearance ("" = follow the phone)

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(AppAppearance.colorScheme(for: appearance))   // nil follows the phone
                .environment(auth)
                .environment(appState)
                .environment(tournaments)
                .environment(player)
        }
    }
}
