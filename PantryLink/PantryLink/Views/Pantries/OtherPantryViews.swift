import MapKit
import SwiftUI

// Basic card for Google Sheet pantries (not on PantryLink yet)
struct BasicPantryCard: View {
    let mapItem: MKMapItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            PLCard {
                VStack(alignment: .leading, spacing: PL.spacingS) {
                    HStack(alignment: .top, spacing: PL.spacingS) {
                        VStack(alignment: .leading, spacing: PL.spacingXS) {
                            Text(mapItem.name ?? String(localized: "Unknown Pantry"))
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)

                            if let city = mapItem.placemark.locality,
                               let state = mapItem.placemark.administrativeArea {
                                Text("\(city), \(state)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Spacer(minLength: PL.spacingS)

                        // Directions button
                        Button {
                            openInMaps(mapItem: mapItem)
                        } label: {
                            Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                                .font(.title3)
                                .foregroundStyle(PL.accent)
                                .frame(minWidth: PL.tapTarget, minHeight: PL.tapTarget)
                        }
                        .buttonStyle(.bordered)
                        .tint(PL.accent)
                        .accessibilityLabel("Get directions to \(mapItem.name ?? "this pantry")")
                    }

                    // Address
                    if let street = mapItem.placemark.thoroughfare {
                        Label(street, systemImage: "location.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    // Phone
                    if let phone = mapItem.phoneNumber {
                        Label(phone, systemImage: "phone.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    // Website
                    if let url = mapItem.url {
                        Label(url.absoluteString, systemImage: "globe")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    // Info indicator
                    HStack(spacing: PL.spacingXS) {
                        Spacer()
                        Text("More info")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(PL.accent)
                        Image(systemName: "chevron.right")
                            .font(.subheadline)
                            .foregroundStyle(PL.accent)
                            .accessibilityHidden(true)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }

    func openInMaps(mapItem: MKMapItem) {
        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }
}

// Popup view for basic pantry information
struct BasicPantryPopUpView: View {
    let mapItem: MKMapItem
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PL.spacingM) {
                    Text(mapItem.name ?? String(localized: "Unknown Pantry"))
                        .font(.title2.bold())
                        .foregroundStyle(.primary)

                    PLCard {
                        VStack(alignment: .leading, spacing: PL.spacingS) {
                            Label("Address", systemImage: "location.fill")
                                .font(.headline)
                                .foregroundStyle(.primary)

                            if let street = mapItem.placemark.thoroughfare,
                               let city = mapItem.placemark.locality,
                               let state = mapItem.placemark.administrativeArea,
                               let zip = mapItem.placemark.postalCode {
                                Text("\(street)\n\(city), \(state) \(zip)")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            } else if let street = mapItem.placemark.thoroughfare {
                                Text(street)
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Not provided")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            }

                            PLPrimaryButton(
                                title: "Get Directions",
                                systemImage: "arrow.triangle.turn.up.right.diamond"
                            ) {
                                mapItem.openInMaps(launchOptions: [
                                    MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
                                ])
                            }
                        }
                    }

                    PLCard {
                        VStack(alignment: .leading, spacing: PL.spacingS) {
                            Label("Phone", systemImage: "phone.fill")
                                .font(.headline)
                                .foregroundStyle(.primary)

                            if let phone = mapItem.phoneNumber {
                                if let phoneURL = URL(string: "tel://\(phone.replacingOccurrences(of: " ", with: ""))") {
                                    Link(destination: phoneURL) {
                                        HStack {
                                            Text(phone)
                                                .font(.body)
                                            Spacer()
                                            Image(systemName: "phone.circle.fill")
                                                .accessibilityHidden(true)
                                        }
                                        .foregroundStyle(PL.accent)
                                        .frame(minHeight: PL.tapTarget)
                                    }
                                    .accessibilityLabel("Call \(mapItem.name ?? "this pantry") at \(phone)")
                                } else {
                                    Text(phone)
                                        .font(.body)
                                        .foregroundStyle(.secondary)
                                }
                            } else {
                                Text("Not provided")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let url = mapItem.url {
                        PLCard {
                            VStack(alignment: .leading, spacing: PL.spacingS) {
                                Label("Website", systemImage: "globe")
                                    .font(.headline)
                                    .foregroundStyle(.primary)

                                Link(destination: url) {
                                    HStack {
                                        Text(url.absoluteString)
                                            .font(.body)
                                            .lineLimit(2)
                                        Spacer()
                                        Image(systemName: "arrow.up.right.square")
                                            .accessibilityHidden(true)
                                    }
                                    .foregroundStyle(PL.accent)
                                    .frame(minHeight: PL.tapTarget)
                                }
                                .accessibilityLabel("Open website for \(mapItem.name ?? "this pantry")")
                            }
                        }
                    }

                    PLCard {
                        VStack(alignment: .leading, spacing: PL.spacingS) {
                            Label("Not on PantryLink yet", systemImage: "info.circle")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text("This pantry can't post updates or send alerts here yet. You can call ahead to check its hours.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(PL.spacingM)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .background(PL.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .tint(PL.accent)
                }
            }
        }
    }
}
