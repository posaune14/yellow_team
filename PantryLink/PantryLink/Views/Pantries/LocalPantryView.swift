//
//  LocalPantryView.swift
//  PantryLink
//
//  Created by Joshua Sambol on 8/6/25.
//

import SwiftUI
import MapKit

struct LocalPantryView: View {
    @ObservedObject var location = LocationManager.shared
    @State var selectedPantry: IdentifiableMapItem? = nil
    @State private var scrolledIndex: Int? = 0
    @State private var openedPantry: Pantry? = nil
    @State private var timedOut = false
    @State private var timeoutTask: Task<Void, Never>? = nil

    /// How long we wait for location + pantries before falling back to Apple Maps.
    private let timeoutSeconds: UInt64 = 15

    private var locationDenied: Bool {
        location.authorizationStatus == .denied || location.authorizationStatus == .restricted
    }

    private var isWorking: Bool {
        !location.locationReady || location.isLoadingPantries
    }

    var body: some View {
        VStack(spacing: PL.spacingM) {
            if locationDenied {
                PLEmptyState(
                    icon: "location.slash",
                    title: "Location is turned off",
                    message: "To show pantries near you, please allow location access. Tap the button below, then choose Location and select \"While Using the App\".",
                    actionTitle: "Open Settings",
                    action: openAppSettings
                )
            } else if timedOut {
                noPantriesNearbyState
            } else if !location.locationReady {
                PLLoadingView(message: "Finding your location...")
            } else if location.isLoadingPantries {
                PLLoadingView(message: "Looking for pantries near you...")
            } else if location.allPantries.isEmpty {
                noPantriesNearbyState
            } else {
                pantryCarousel
            }
        }
        .frame(maxWidth: .infinity)
        .sheet(item: $selectedPantry) { pantry in
            BasicPantryPopUpView(mapItem: pantry.mapItem)
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $openedPantry) { pantry in
            PantrySheet(pantryID: pantry.id)
        }
        .onAppear {
            location.checkLocationAuthorization()
            // The location may have arrived while another tab was open
            if location.locationReady && location.allPantries.isEmpty && !location.isLoadingPantries {
                location.findPantries()
            }
            startTimeout()
        }
        .onDisappear {
            timeoutTask?.cancel()
        }
        .onChange(of: location.locationReady) { _, newValue in
            if newValue && !timedOut {
                location.findPantries()
            }
        }
    }

    // Shown when no pantry is within 30 miles, or the search took too long
    private var noPantriesNearbyState: some View {
        VStack(spacing: PL.spacingS) {
            PLEmptyState(
                icon: "mappin.slash",
                title: "Uh oh! We cannot locate any pantries near you.",
                message: "You can still find food pantries in your area using Apple Maps.",
                actionTitle: "Find Pantries in Maps",
                action: openPantrySearchInMaps
            )
            Button("Try Again", action: retry)
                .font(.body.weight(.semibold))
                .tint(PL.accent)
                .frame(minHeight: PL.tapTarget)
        }
    }

    // MARK: - Timeout / retry

    private func startTimeout() {
        timeoutTask?.cancel()
        guard isWorking else { return }
        timeoutTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: timeoutSeconds * 1_000_000_000)
            guard !Task.isCancelled, isWorking else { return }
            location.cancelPantrySearch() // stop the spinner
            timedOut = true
        }
    }

    /// Re-checks location permission, then searches again.
    private func retry() {
        timedOut = false
        location.checkLocationAuthorization()   // re-reads permission; asks if not decided yet
        if locationDenied { return }            // the "Location is turned off" state takes over
        if location.locationReady {
            location.findPantries()
        }
        startTimeout()
    }

    /// Opens Apple Maps showing pantries near the user.
    private func openPantrySearchInMaps() {
        PantryMapsLauncher.openPantries(near: location.lastKnownLocation)
    }

    // Swipeable carousel of nearby pantries (sorted by distance, max 20).
    // Cards are slightly narrower than the screen so the next card peeks in
    // from the edge, making it obvious there's more to swipe to.
    private var pantryCarousel: some View {
        VStack(spacing: PL.spacingS) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: PL.spacingM) {
                    ForEach(Array(location.allPantries.enumerated()), id: \.offset) { index, pantry in
                        pantryCard(for: pantry)
                            .containerRelativeFrame(.horizontal) { length, _ in
                                length * 0.85
                            }
                            .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $scrolledIndex)
            .scrollIndicators(.hidden)

            // Position indicator so users know they can swipe through the list
            HStack(spacing: PL.spacingXS) {
                Image(systemName: "hand.draw")
                    .font(.caption)
                    .accessibilityHidden(true)
                Text("Pantry \((scrolledIndex ?? 0) + 1) of \(location.allPantries.count) — swipe to see more")
                    .font(.caption)
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Pantry \((scrolledIndex ?? 0) + 1) of \(location.allPantries.count). Swipe left or right to browse pantries.")
        }
    }

    private func pantryCard(for pantry: MKMapItem) -> some View {
        let linkPantry = location.pantryLinkByItem[ObjectIdentifier(pantry)]
        return PLCard {
            VStack(alignment: .leading, spacing: PL.spacingM) {
                Button {
                    if let linkPantry {
                        openedPantry = linkPantry
                    } else {
                        selectedPantry = IdentifiableMapItem(mapItem: pantry)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: PL.spacingS) {
                        SnapshotImageView(coordinate: pantry.placemark.coordinate, location: location)
                            .frame(height: 200)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .allowsHitTesting(false)

                        Text(pantry.name ?? String(localized: "Unknown Pantry"))
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)

                        if let distanceText = distanceText(for: pantry) {
                            Text(distanceText)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        if linkPantry != nil {
                            Label("On PantryLink · tap to see posts", systemImage: "checkmark.seal.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(PL.accent)
                        } else {
                            Text("Tap for details")
                                .font(.caption)
                                .foregroundStyle(PL.accent)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Shows details about this pantry")

                HStack(spacing: PL.spacingS) {
                    PLSecondaryButton(
                        title: "Get Directions",
                        systemImage: "arrow.triangle.turn.up.right.diamond"
                    ) {
                        openPantryInMaps(pantry: pantry)
                    }
                    if let linkPantry {
                        FavoriteButton(pantry: linkPantry)
                    }
                }
            }
        }
    }

    // Friendly distance like "1.2 miles away"
    private func distanceText(for pantry: MKMapItem) -> String? {
        guard let pantryLocation = pantry.placemark.location,
              let userLocation = location.lastKnownLocation else { return nil }
        let userCLLocation = CLLocation(latitude: userLocation.latitude, longitude: userLocation.longitude)
        let distance = pantryLocation.distance(from: userCLLocation)
        let distanceInMiles = distance * 0.000621371
        return String(localized: "\(distanceInMiles, specifier: "%.1f") miles away")
    }

    // Open the app's page in the Settings app so the user can allow location
    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // Open Apple Maps with the pantry location
    func openPantryInMaps(pantry: MKMapItem) {
        // If placemark.location is nil, create a new placemark with just coordinate
        if pantry.placemark.location == nil {
            let coordinate = pantry.placemark.coordinate
            let newPlacemark = MKPlacemark(coordinate: coordinate)
            let newMapItem = MKMapItem(placemark: newPlacemark)
            newMapItem.name = pantry.name
            newMapItem.openInMaps(launchOptions: [
                MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
            ])
        } else {
            // Use the pantry MKMapItem directly - it already has all the data configured
            pantry.openInMaps(launchOptions: [
                MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
            ])
        }
    }
}

#Preview {
    ScrollView {
        LocalPantryView()
            .padding()
    }
    .background(PL.background)
}
