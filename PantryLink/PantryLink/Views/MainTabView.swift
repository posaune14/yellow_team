import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var router: AlertRouter

    private struct OpenedPantry: Identifiable {
        let id: String
    }

    var body: some View {
        TabView {
            PantriesView()
                .tabItem { Label("Pantries", systemImage: "mappin.and.ellipse") }
            StreamView()
                .tabItem { Label("Stream", systemImage: "megaphone.fill") }
        }
        .sheet(item: Binding(
            get: { router.pantryID.map(OpenedPantry.init) },
            set: { router.pantryID = $0?.id }
        )) { opened in
            PantrySheet(pantryID: opened.id)
        }
    }
}
