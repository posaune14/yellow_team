import SwiftUI

@main
struct PantryLinkApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false

    var body: some Scene {
        WindowGroup {
            Group {
                if hasSeenWelcome {
                    MainTabView()
                } else {
                    OnboardingView(onFinish: { hasSeenWelcome = true })
                }
            }
            .environmentObject(PantryStore.shared)
            .environmentObject(AlertSettings.shared)
            .environmentObject(AlertRouter.shared)
            .tint(PL.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await PantryStore.shared.load() }
            Task { await AlertSettings.shared.refreshPermission() }
            AlertSettings.shared.sync()
        }
    }
}
