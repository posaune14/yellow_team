import SwiftUI

/// A PantryLink pantry in a list: name, address and heart. Tapping opens its details.
struct PantryCard: View {
    let pantry: Pantry

    var body: some View {
        HStack(spacing: PL.spacingS) {
            NavigationLink {
                PantryDetailView(pantryID: pantry.id)
            } label: {
                VStack(alignment: .leading, spacing: PL.spacingXS) {
                    Text(pantry.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if let address = pantry.address, !address.isEmpty {
                        Text(address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: PL.tapTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            FavoriteButton(pantry: pantry)
        }
        .padding(PL.spacingM)
        .background(PL.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: PL.cornerRadius))
    }
}
