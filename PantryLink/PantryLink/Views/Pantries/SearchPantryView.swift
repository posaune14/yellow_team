import MapKit
import SwiftUI

/// Finds pantries by name, or near a city, town or zip code.
struct SearchPantryView: View {
    @EnvironmentObject private var store: PantryStore
    @ObservedObject private var locationManager = LocationManager.shared
    @State private var searchText = ""
    @State private var searchPlace: SearchPlace?
    @State private var isFindingPlace = false
    @State private var selectedMapItem: IdentifiableMapItem?

    /// Pantries farther than this from the searched place aren't "nearby".
    private let nearbyRadiusMiles = 30.0

    private struct SearchPlace {
        let label: String  // such as "New Haven, CT"
        let location: CLLocation
    }

    private struct Results {
        var matching: [Pantry] = []
        var otherMatching: [MKMapItem] = []
        var nearby: [(pantry: Pantry, miles: Double)] = []
        var otherNearby: [(item: MKMapItem, miles: Double)] = []

        var count: Int { matching.count + otherMatching.count + nearby.count + otherNearby.count }
    }

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: - Searching

    /// Sheet pantries that aren't also on PantryLink, so each pantry shows once.
    private var otherPantries: [MKMapItem] {
        locationManager.knownNJPantries.filter { item in
            !store.pantries.contains {
                PantryMatching.isSamePantry(item, $0, pantryLocation: locationManager.pantryLinkLocation(for: $0))
            }
        }
    }

    private func matches(_ fields: String?...) -> Bool {
        query.isEmpty || fields.contains { $0?.localizedCaseInsensitiveContains(query) == true }
    }

    private var results: Results {
        var results = Results()
        let others = otherPantries
        results.matching = store.pantries.filter { matches($0.name, $0.address) }
        results.otherMatching = others.filter {
            matches($0.name, $0.placemark.locality, $0.placemark.administrativeArea, $0.placemark.postalCode)
        }
        guard let place = searchPlace, !query.isEmpty else { return results }

        let shown = Set(results.matching.map(\.id))
        let otherShown = Set(results.otherMatching.map(ObjectIdentifier.init))
        results.nearby = store.pantries
            .filter { !shown.contains($0.id) }
            .compactMap { pantry in
                miles(from: place, to: locationManager.pantryLinkLocation(for: pantry)).map { (pantry, $0) }
            }
            .sorted { $0.miles < $1.miles }
        results.otherNearby = others
            .filter { !otherShown.contains(ObjectIdentifier($0)) }
            .compactMap { item in miles(from: place, to: item.placemark.location).map { (item, $0) } }
            .sorted { $0.miles < $1.miles }
        return results
    }

    /// Nil if it is too far away or its location isn't known.
    private func miles(from place: SearchPlace, to location: CLLocation?) -> Double? {
        guard let location else { return nil }
        let miles = location.distance(from: place.location) / 1609.344
        return miles <= nearbyRadiusMiles ? miles : nil
    }

    // MARK: - Layout

    var body: some View {
        ScrollView {
            content(results)
                .padding(PL.spacingM)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
        }
        .background(PL.background.ignoresSafeArea())
        .navigationTitle("Search Pantries")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name, city, or zip code")
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .sheet(item: $selectedMapItem) { item in
            BasicPantryPopUpView(mapItem: item.mapItem)
                .presentationDetents([.medium, .large])
        }
        .task { if !store.hasLoaded { await store.load() } }
        .task(id: query) { await findPlace() }
    }

    @ViewBuilder
    private func content(_ results: Results) -> some View {
        if results.count > 0 {
            LazyVStack(alignment: .leading, spacing: PL.spacingM) {
                if !query.isEmpty {
                    Text("\(results.count) results found")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if !results.matching.isEmpty {
                    PLSectionHeader(title: "PantryLink Pantries", subtitle: "Save one to get its alerts.")
                    ForEach(results.matching) { PantryCard(pantry: $0) }
                }
                if !results.otherMatching.isEmpty {
                    PLSectionHeader(title: "Other Pantries", subtitle: "These pantries don't post on PantryLink yet.")
                    ForEach(results.otherMatching, id: \.self) { otherCard($0) }
                }
                if let searchPlace, !results.nearby.isEmpty || !results.otherNearby.isEmpty {
                    PLSectionHeader(
                        title: "Pantries near \(searchPlace.label)",
                        subtitle: "Sorted by distance, within \(Int(nearbyRadiusMiles)) miles."
                    )
                    ForEach(results.nearby, id: \.pantry.id) { entry in
                        VStack(alignment: .leading, spacing: PL.spacingXS) {
                            DistanceLabel(miles: entry.miles)
                            PantryCard(pantry: entry.pantry)
                        }
                    }
                    ForEach(results.otherNearby, id: \.item) { entry in
                        VStack(alignment: .leading, spacing: PL.spacingXS) {
                            DistanceLabel(miles: entry.miles)
                            otherCard(entry.item)
                        }
                    }
                }
            }
        } else if isFindingPlace || (!store.hasLoaded && !store.loadFailed) {
            PLLoadingView(message: "Looking for pantries...")
        } else if store.loadFailed && query.isEmpty {
            PLEmptyState(
                icon: "wifi.exclamationmark",
                title: "We couldn't load pantries",
                message: "Please check your internet connection and try again.",
                actionTitle: "Try Again",
                action: { Task { await store.load() } }
            )
        } else {
            PLEmptyState(
                icon: "mappin.slash",
                title: "No pantries found",
                message: "You can still find food pantries in your area using Apple Maps.",
                actionTitle: "Find Pantries in Maps",
                action: openPantrySearchInMaps
            )
        }
    }

    private func otherCard(_ item: MKMapItem) -> some View {
        BasicPantryCard(mapItem: item) { selectedMapItem = IdentifiableMapItem(mapItem: item) }
    }

    // MARK: - Places

    /// Waits for a pause in typing, then checks if the text is a city, town or zip code.
    private func findPlace() async {
        searchPlace = nil
        guard query.count >= 3 else {
            isFindingPlace = false
            return
        }
        isFindingPlace = true
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }
        let place = await place(named: query)
        guard !Task.isCancelled else { return }
        if place != nil { await locationManager.geocodePantryLinkAddresses(store.pantries) }
        guard !Task.isCancelled else { return }
        searchPlace = place
        isFindingPlace = false
    }

    private func place(named query: String) async -> SearchPlace? {
        // Prefer places near the user, or in New Jersey if we don't know where they are.
        let center = locationManager.lastKnownLocation ?? CLLocationCoordinate2D(latitude: 40.22, longitude: -74.76)
        let region = CLCircularRegion(center: center, radius: 300_000, identifier: "search-bias")
        guard let placemark = try? await CLGeocoder()
            .geocodeAddressString(query, in: region, preferredLocale: Locale(identifier: "en_US")).first,
            let location = placemark.location,
            // Only an area counts, not a street or business that contains the word.
            placemark.thoroughfare == nil,
            let name = placemark.locality ?? placemark.postalCode ?? placemark.subAdministrativeArea
        else { return nil }
        let label = [name, placemark.administrativeArea].compactMap { $0 }.joined(separator: ", ")
        return SearchPlace(label: label, location: location)
    }

    private func openPantrySearchInMaps() {
        PantryMapsLauncher.openPantries(
            near: searchPlace?.location.coordinate ?? (query.isEmpty ? locationManager.lastKnownLocation : nil),
            placeName: query
        )
    }
}

/// Such as "4.2 miles away", shown above nearby results.
struct DistanceLabel: View {
    let miles: Double

    var body: some View {
        Label("\(miles, specifier: "%.1f") miles away", systemImage: "location.circle.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(PL.accent)
            .padding(.leading, PL.spacingXS)
    }
}
