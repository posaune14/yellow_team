import CoreLocation
import UIKit
import UserNotifications

/// Favorite pantries and the alerts switch. Both are saved on this phone.
///
/// The server decides who gets each alert, so it is sent a copy of these plus a
/// rounded location. That only happens if the user allowed notifications.
@MainActor
final class AlertSettings: ObservableObject {
    static let shared = AlertSettings()

    /// How close a pantry has to be to count as nearby. The server uses the same distance.
    static let nearbyMiles = 10.0

    enum KnownLocation: Equatable {
        case unknown      // still waiting, so leave the server's copy alone
        case off          // the user turned location off, so erase it
        case at(latitude: Double, longitude: Double)
    }

    @Published private(set) var favorites: Set<String> {
        didSet { defaults.set(favorites.sorted(), forKey: "favoritePantries") }
    }
    @Published var alertsEnabled: Bool {
        didSet {
            defaults.set(alertsEnabled, forKey: "alertsEnabled")
            sync()
        }
    }
    @Published private(set) var permission: UNAuthorizationStatus = .notDetermined

    private let defaults = UserDefaults.standard
    private var location = KnownLocation.unknown
    private var deviceToken: String?
    private var lastSent: NSDictionary?
    private var pendingSync: Task<Void, Never>?

    private init() {
        favorites = Set(defaults.stringArray(forKey: "favoritePantries") ?? [])
        alertsEnabled = defaults.object(forKey: "alertsEnabled") as? Bool ?? true
    }

    func isFavorite(_ pantryID: String) -> Bool {
        favorites.contains(pantryID)
    }

    func toggleFavorite(_ pantryID: String) {
        if favorites.remove(pantryID) == nil {
            favorites.insert(pantryID)
            Task { await requestPermission() }
        }
        sync()
    }

    // MARK: - Permission

    /// Asks once. After that iOS remembers the answer and this does nothing new.
    func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refreshPermission()
    }

    /// Checks the current permission and, if allowed, asks Apple for this phone's token.
    func refreshPermission() async {
        permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        if permission == .authorized {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    // MARK: - Telling the server

    func setDeviceToken(_ token: String) {
        deviceToken = token
        sync()
    }

    func setLocation(_ coordinate: CLLocationCoordinate2D) {
        // Two decimals is about half a mile, so the exact spot never leaves the phone.
        update(.at(latitude: (coordinate.latitude * 100).rounded() / 100,
                   longitude: (coordinate.longitude * 100).rounded() / 100))
    }

    func setLocationOff() {
        update(.off)
    }

    private func update(_ newLocation: KnownLocation) {
        guard newLocation != location else { return }
        location = newLocation
        sync()
    }

    private var registration: [String: Any]? {
        guard let deviceToken else { return nil }
        var body: [String: Any] = [
            "device_token": deviceToken,
            "favorites": favorites.sorted(),
            "alerts_enabled": alertsEnabled,
        ]
        switch location {
        case _ where !alertsEnabled: body["location"] = NSNull()
        case .unknown: break
        case .off: body["location"] = NSNull()
        case .at(let latitude, let longitude): body["location"] = ["latitude": latitude, "longitude": longitude]
        }
        return body
    }

    /// Sends the settings if they changed. Waits a moment so quick taps become one
    /// request, and retries because the server can take a minute to wake up.
    func sync() {
        pendingSync?.cancel()
        pendingSync = Task {
            for delay in [1, 15, 60] {
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let body = registration, lastSent?.isEqual(to: body) != true else { return }
                do {
                    try await API.registerDevice(body)
                    lastSent = body as NSDictionary
                    return
                } catch {
                    print("Saving alert settings failed: \(error.localizedDescription)")
                }
            }
        }
    }
}
