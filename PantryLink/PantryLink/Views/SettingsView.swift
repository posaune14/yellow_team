import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var alerts: AlertSettings
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                Toggle("Pantry alerts", isOn: $alerts.alertsEnabled)
                switch alerts.permission {
                case .denied:
                    Button("Allow notifications in Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                case .notDetermined:
                    Button("Allow notifications") { Task { await alerts.requestPermission() } }
                default:
                    EmptyView()
                }
            } footer: {
                Text("You get an alert when a pantry you saved, or one within 10 miles of where you last opened the app, posts an update. Your saved pantries are kept on this phone. While alerts are on, PantryLink also stores them with your approximate location so it knows who to alert.")
            }

            Section("About") {
                Link("Privacy Policy", destination: URL(string: "https://www.pantrylink.net/privacy")!)
                Link("Congressional App Challenge winner, 2025", destination: URL(string: "https://congressionalappchallenge.us")!)
            }

            Section("Made with ❤️ by the Yellow Team") {
                Link("Joshua Sambol", destination: URL(string: "https://joshuasambol.com")!)
                ForEach(["Michael Youtz", "Nippur Bhavsar", "Naisha Singh", "Sina Hernandez"], id: \.self) { name in
                    Text(verbatim: name)
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task { await alerts.refreshPermission() }
    }
}
