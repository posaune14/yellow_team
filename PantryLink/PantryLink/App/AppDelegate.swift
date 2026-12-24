import UIKit
import UserNotifications

/// The pantry to open after someone taps an alert.
@MainActor
final class AlertRouter: ObservableObject {
    static let shared = AlertRouter()
    @Published var pantryID: String?
    private init() {}
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        removeOldAccountData()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        AlertSettings.shared.setDeviceToken(deviceToken.map { String(format: "%02x", $0) }.joined())
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Couldn't get a push token: \(error.localizedDescription)")
    }

    /// Before 2.0 the app had logins and saved the user's name, email and phone number.
    private func removeOldAccountData() {
        for key in ["loggedInUser", "isLoggedIn", "isGuest", "hasCompletedOnboarding"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}

extension AppDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let id = response.notification.request.content.userInfo["pantry_id"] as? String else { return }
        await MainActor.run { AlertRouter.shared.pantryID = id }
        await PantryStore.shared.load()
    }

    /// Show alerts while the app is open too, and load the new post.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        Task { await PantryStore.shared.load() }
        return [.banner, .list, .sound]
    }
}
