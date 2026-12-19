import SwiftUI
import FirebaseCore
import FirebaseAppCheck
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        return true
    }
}

@main
struct BrainTraceApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    @StateObject private var store = TournamentStore(seed: Tournament.demoSamples())
    @StateObject private var session = DemoSession()
    @StateObject private var quiz = QuizStore()

    init() {
        let providerFactory = AppCheckDebugProviderFactory()
        AppCheck.setAppCheckProviderFactory(providerFactory)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(TournamentStore(seed: Tournament.demoSamples()))
                .environmentObject(DemoSession())
                .environmentObject(QuizStore())      // new
        }
    }
}
