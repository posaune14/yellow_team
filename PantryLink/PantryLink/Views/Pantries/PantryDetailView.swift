import MapKit
import SwiftUI

/// Contact details, directions and posts of a PantryLink pantry.
struct PantryDetailView: View {
    let pantryID: String
    @EnvironmentObject private var store: PantryStore

    var body: some View {
        ScrollView {
            if let pantry = store.pantry(id: pantryID) {
                details(pantry)
            } else if store.loadFailed {
                PLEmptyState(
                    icon: "wifi.slash",
                    title: "We couldn't load this pantry",
                    message: "Please check your internet connection and try again.",
                    actionTitle: "Try Again",
                    action: { Task { await store.load() } }
                )
            } else if store.hasLoaded {
                PLEmptyState(icon: "mappin.slash", title: "Pantry not found", message: "This pantry is no longer on PantryLink.")
            } else {
                PLLoadingView()
            }
        }
        .frame(maxWidth: .infinity)
        .background(PL.background.ignoresSafeArea())
        .navigationTitle(store.pantry(id: pantryID)?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let pantry = store.pantry(id: pantryID) {
                ToolbarItem(placement: .topBarTrailing) { FavoriteButton(pantry: pantry) }
            }
        }
    }

    private func details(_ pantry: Pantry) -> some View {
        VStack(alignment: .leading, spacing: PL.spacingM) {
            Text(pantry.name)
                .font(.title.bold())
                .accessibilityAddTraits(.isHeader)

            PLCard {
                VStack(alignment: .leading, spacing: PL.spacingM) {
                    row("Address", icon: "location.fill", value: pantry.address)
                    row("Phone", icon: "phone.fill", value: pantry.phoneNumber, link: phoneURL(pantry.phoneNumber))
                    row("Email", icon: "envelope.fill", value: pantry.email, link: pantry.email.flatMap { URL(string: "mailto:\($0)") })
                    row("Website", icon: "globe", value: pantry.website, link: pantry.website.flatMap(URL.init))
                }
            }

            if let address = pantry.address, !address.isEmpty {
                PLPrimaryButton(title: "Get Directions", systemImage: "arrow.triangle.turn.up.right.diamond") {
                    openDirections(to: pantry, address: address)
                }
            }

            PLSectionHeader(title: "Posts").padding(.top, PL.spacingS)
            if pantry.stream.isEmpty {
                Text("No posts yet. Save this pantry to get an alert when it posts.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(pantry.posts) { PostCard(post: $0) }
            }
        }
        .padding(PL.spacingM)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func row(_ label: LocalizedStringKey, icon: String, value: String?, link: URL? = nil) -> some View {
        if let value, !value.isEmpty {
            VStack(alignment: .leading, spacing: PL.spacingXS) {
                Label(label, systemImage: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let link {
                    Link(destination: link) {
                        Text(value)
                            .underline()
                            .multilineTextAlignment(.leading)
                            .frame(minHeight: PL.tapTarget)
                    }
                    .tint(PL.accent)
                } else {
                    Text(value).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func phoneURL(_ phone: String?) -> URL? {
        let digits = (phone ?? "").filter { $0.isNumber || $0 == "+" }
        return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
    }

    private func openDirections(to pantry: Pantry, address: String) {
        Task {
            var location = LocationManager.shared.pantryLinkLocation(for: pantry)
            if location == nil {
                location = try? await CLGeocoder().geocodeAddressString(address).first?.location
            }
            guard let location else {
                PantryMapsLauncher.openSearch(for: "\(pantry.name), \(address)")
                return
            }
            let item = MKMapItem(placemark: MKPlacemark(coordinate: location.coordinate))
            item.name = pantry.name
            item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
        }
    }
}

/// The details in a sheet, used when there is no page to go back to.
struct PantrySheet: View {
    let pantryID: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PantryDetailView(pantryID: pantryID)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}
