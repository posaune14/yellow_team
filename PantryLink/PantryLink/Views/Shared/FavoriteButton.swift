import SwiftUI

/// The heart that saves a pantry on this phone and turns on its alerts.
struct FavoriteButton: View {
    let pantry: Pantry
    @EnvironmentObject private var alerts: AlertSettings

    private var isFavorite: Bool { alerts.isFavorite(pantry.id) }

    var body: some View {
        Button {
            alerts.toggleFavorite(pantry.id)
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.title2)
                .foregroundStyle(PL.accent)
                .frame(minWidth: PL.tapTarget, minHeight: PL.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isFavorite)
        .accessibilityLabel(isFavorite ? "Remove \(pantry.name) from saved pantries" : "Save \(pantry.name)")
    }
}
