import SwiftUI

/// First tab: pantries near you, search, and the ones you saved.
struct PantriesView: View {
    @EnvironmentObject private var store: PantryStore
    @EnvironmentObject private var alerts: AlertSettings

    private var savedPantries: [Pantry] {
        store.pantries
            .filter { alerts.isFavorite($0.id) }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PL.spacingL) {
                    searchLink

                    VStack(alignment: .leading, spacing: PL.spacingM) {
                        PLSectionHeader(title: "Pantries near you")
                        LocalPantryView()
                    }

                    if !savedPantries.isEmpty {
                        VStack(alignment: .leading, spacing: PL.spacingM) {
                            PLSectionHeader(title: "Saved pantries")
                            ForEach(savedPantries) { PantryCard(pantry: $0) }
                        }
                    }
                }
                .padding(PL.spacingM)
                .frame(maxWidth: 800)
                .frame(maxWidth: .infinity)
            }
            .background(PL.background.ignoresSafeArea())
            .navigationTitle("PantryLink")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
        }
    }

    private var searchLink: some View {
        NavigationLink {
            SearchPantryView()
        } label: {
            Label("Search by name, city, or zip code", systemImage: "magnifyingglass")
                .font(.body)
                .foregroundStyle(.secondary)
                .padding(PL.spacingM)
                .frame(maxWidth: .infinity, minHeight: PL.tapTarget, alignment: .leading)
                .background(PL.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: PL.cornerRadius))
        }
        .buttonStyle(.plain)
    }
}
