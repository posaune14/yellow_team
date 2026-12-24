//
//  SearchPantryView.swift
//  PantryLink
//
//  Created by Joshua Sambol on 1/24/26.
//

import SwiftUI
import MapKit

struct SearchPantryView: View {
    @StateObject private var viewModel = StreamViewViewModel()
    @ObservedObject var locationManager = LocationManager.shared
    @State private var searchText = ""
    @State private var pantryLinkPantries: [Pantry] = [] // Pantries with stock from API
    @State private var googleSheetPantries: [MKMapItem] = [] // Pantries from Google Sheets only
    @State private var isLoading = true
    @State private var loadFailed = false
    @State private var selectedPantry: Pantry?
    @State private var selectedMapItem: IdentifiableMapItem?
    @State private var showDetailView = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Location search: when the text is a city/town/zip, show pantries near it
    @State private var searchPlace: SearchPlace?
    @State private var isGeocoding = false
    @State private var pantryLinkCoordinates: [String: CLLocation] = [:] // pantry id -> geocoded address

    /// Pantries farther than this from the searched place aren't considered "nearby".
    private let nearbyRadiusMiles: Double = 30

    struct SearchPlace: Equatable {
        let label: String          // e.g. "New Haven, CT"
        let location: CLLocation
        static func == (a: SearchPlace, b: SearchPlace) -> Bool {
            a.label == b.label && a.location.coordinate.latitude == b.location.coordinate.latitude
                && a.location.coordinate.longitude == b.location.coordinate.longitude
        }
    }

    private func miles(_ meters: CLLocationDistance) -> Double { meters / 1609.344 }

    // PantryLink pantries near the searched place (that didn't already match by text)
    var nearbyPantryLinkPantries: [(pantry: Pantry, miles: Double)] {
        guard let place = searchPlace else { return [] }
        let alreadyShown = Set(filteredPantryLinkPantries.map(\.id))
        return pantryLinkPantries.compactMap { pantry in
            guard !alreadyShown.contains(pantry.id),
                  let loc = pantryLinkCoordinates[pantry.id] else { return nil }
            let d = miles(loc.distance(from: place.location))
            return d <= nearbyRadiusMiles ? (pantry, d) : nil
        }
        .sorted { $0.miles < $1.miles }
    }

    // Other (Google Sheet) pantries near the searched place
    var nearbyGoogleSheetPantries: [(mapItem: MKMapItem, miles: Double)] {
        guard let place = searchPlace else { return [] }
        let alreadyShown = Set(filteredGoogleSheetPantries.map { ObjectIdentifier($0) })
        return googleSheetPantries.compactMap { item in
            guard !alreadyShown.contains(ObjectIdentifier(item)) else { return nil }
            let c = item.placemark.coordinate
            let d = miles(CLLocation(latitude: c.latitude, longitude: c.longitude).distance(from: place.location))
            return d <= nearbyRadiusMiles ? (item, d) : nil
        }
        .sorted { $0.miles < $1.miles }
    }

    var hasAnyResults: Bool {
        !filteredPantryLinkPantries.isEmpty || !filteredGoogleSheetPantries.isEmpty
            || !nearbyPantryLinkPantries.isEmpty || !nearbyGoogleSheetPantries.isEmpty
    }

    // Filter PantryLink pantries based on search text
    var filteredPantryLinkPantries: [Pantry] {
        if searchText.isEmpty {
            return pantryLinkPantries
        }

        let lowercasedSearch = searchText.lowercased()

        return pantryLinkPantries.filter { pantry in
            // Search by pantry name
            let nameMatch = pantry.name.lowercased().contains(lowercasedSearch)

            // Search by address (includes city, state, zip)
            let addressMatch = pantry.address?.lowercased().contains(lowercasedSearch) ?? false

            // Extract and search by zip code specifically
            let zipMatch = extractZipCode(from: pantry.address ?? "").contains(searchText)

            // Search by items in stock
            let itemMatch = pantry.stock?.contains { item in
                item.name.lowercased().contains(lowercasedSearch) ||
                item.type.lowercased().contains(lowercasedSearch)
            } ?? false

            return nameMatch || addressMatch || zipMatch || itemMatch
        }
    }

    // Filter Google Sheet pantries based on search text (no item search)
    var filteredGoogleSheetPantries: [MKMapItem] {
        if searchText.isEmpty {
            return googleSheetPantries
        }

        let lowercasedSearch = searchText.lowercased()

        return googleSheetPantries.filter { mapItem in
            // Search by pantry name
            let nameMatch = mapItem.name?.lowercased().contains(lowercasedSearch) ?? false

            // Search by city
            let cityMatch = mapItem.placemark.locality?.lowercased().contains(lowercasedSearch) ?? false

            // Search by state
            let stateMatch = mapItem.placemark.administrativeArea?.lowercased().contains(lowercasedSearch) ?? false

            // Search by zip code
            let zipMatch = mapItem.placemark.postalCode?.contains(searchText) ?? false

            return nameMatch || cityMatch || stateMatch || zipMatch
        }
    }

    // Get matching items for a pantry (for display purposes)
    func getMatchingItems(for pantry: Pantry) -> [PantryItem] {
        guard !searchText.isEmpty,
              let stock = pantry.stock else {
            return []
        }

        let lowercasedSearch = searchText.lowercased()
        return stock.filter { item in
            item.name.lowercased().contains(lowercasedSearch) ||
            item.type.lowercased().contains(lowercasedSearch)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PL.background
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Search Bar
                    HStack(spacing: PL.spacingS) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)

                        TextField("Search by name, item, city, or zip code", text: $searchText)
                            .font(.body)
                            .frame(minHeight: PL.tapTarget)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .frame(minWidth: PL.tapTarget, minHeight: PL.tapTarget)
                            }
                            .accessibilityLabel("Clear search")
                        }
                    }
                    .padding(.horizontal, PL.spacingM)
                    .background(PL.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: PL.cornerRadius))
                    .padding(.horizontal, PL.spacingM)
                    .padding(.bottom, PL.spacingM)
                    .frame(maxWidth: 700)

                    // Results
                    if isLoading {
                        PLLoadingView(message: "Loading pantries...")
                        Spacer()
                    } else if loadFailed {
                        PLEmptyState(
                            icon: "wifi.exclamationmark",
                            title: "We couldn't load pantries",
                            message: "Please check your internet connection and try again.",
                            actionTitle: "Try Again",
                            action: { Task { await loadPantries() } }
                        )
                        Spacer()
                    } else if !hasAnyResults {
                        if searchText.isEmpty {
                            PLEmptyState(
                                icon: "building.2",
                                title: "No pantries yet",
                                message: "No pantries are available right now. Please check back soon.",
                                actionTitle: "Try Again",
                                action: { Task { await loadPantries() } }
                            )
                        } else if isGeocoding {
                            PLLoadingView(message: "Looking for pantries nearby...")
                        } else {
                            PLEmptyState(
                                icon: "mappin.slash",
                                title: "Uh oh! We cannot locate any pantries near you.",
                                message: "You can still find food pantries in your area using Apple Maps.",
                                actionTitle: "Find Pantries in Maps",
                                action: openPantrySearchInMaps
                            )
                        }
                        Spacer()
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: PL.spacingM) {
                                // Show count of results
                                if !searchText.isEmpty {
                                    let totalResults = filteredPantryLinkPantries.count + filteredGoogleSheetPantries.count
                                        + nearbyPantryLinkPantries.count + nearbyGoogleSheetPantries.count
                                    Text("\(totalResults) result\(totalResults == 1 ? "" : "s") found")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }

                                // PantryLink Pantries Section
                                if !filteredPantryLinkPantries.isEmpty {
                                    PLSectionHeader(
                                        title: "PantryLink Pantries",
                                        subtitle: "These pantries share what food they have."
                                    )

                                    ForEach(filteredPantryLinkPantries) { pantry in
                                        PantrySearchCard(
                                            pantry: pantry,
                                            searchText: searchText,
                                            matchingItems: getMatchingItems(for: pantry)
                                        ) {
                                            selectedPantry = pantry
                                            showDetailView = true
                                        }
                                    }
                                }

                                // Google Sheet Pantries Section
                                if !filteredGoogleSheetPantries.isEmpty {
                                    PLSectionHeader(
                                        title: "Other Pantries",
                                        subtitle: "These pantries don't share their food list yet."
                                    )
                                    .padding(.top, filteredPantryLinkPantries.isEmpty ? 0 : PL.spacingS)

                                    ForEach(Array(filteredGoogleSheetPantries.enumerated()), id: \.offset) { _, mapItem in
                                        BasicPantryCard(mapItem: mapItem) {
                                            selectedMapItem = IdentifiableMapItem(mapItem: mapItem)
                                        }
                                    }
                                }

                                // Pantries near the searched city / town / zip
                                if let place = searchPlace,
                                   !nearbyPantryLinkPantries.isEmpty || !nearbyGoogleSheetPantries.isEmpty {
                                    let hasTextMatches = !filteredPantryLinkPantries.isEmpty || !filteredGoogleSheetPantries.isEmpty
                                    PLSectionHeader(
                                        title: "Pantries near \(place.label)",
                                        subtitle: "Sorted by distance, within \(Int(nearbyRadiusMiles)) miles."
                                    )
                                    .padding(.top, hasTextMatches ? PL.spacingS : 0)

                                    ForEach(nearbyPantryLinkPantries, id: \.pantry.id) { entry in
                                        VStack(alignment: .leading, spacing: PL.spacingXS) {
                                            DistanceLabel(miles: entry.miles)
                                            PantrySearchCard(
                                                pantry: entry.pantry,
                                                searchText: searchText,
                                                matchingItems: []
                                            ) {
                                                selectedPantry = entry.pantry
                                                showDetailView = true
                                            }
                                        }
                                    }

                                    ForEach(Array(nearbyGoogleSheetPantries.enumerated()), id: \.offset) { _, entry in
                                        VStack(alignment: .leading, spacing: PL.spacingXS) {
                                            DistanceLabel(miles: entry.miles)
                                            BasicPantryCard(mapItem: entry.mapItem) {
                                                selectedMapItem = IdentifiableMapItem(mapItem: entry.mapItem)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, PL.spacingM)
                            .padding(.bottom, PL.spacingXL)
                            .frame(maxWidth: 700)
                            .frame(maxWidth: .infinity)
                            .animation(reduceMotion ? nil : .default, value: searchText)
                        }
                    }
                }
            }
            .navigationTitle("Search Pantries")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showDetailView) {
                if let pantry = selectedPantry {
                    PantryDetailView(pantry: pantry)
                }
            }
            .sheet(item: $selectedMapItem) { mapItem in
                BasicPantryPopUpView(mapItem: mapItem.mapItem)
                    .presentationDetents([.medium, .large])
            }
        }
        .task {
            await loadPantries()
        }
        .task(id: searchText) {
            await updateSearchPlace()
        }
    }

    // MARK: - Location search

    /// Debounces typing, then tries to interpret the search text as a place (city, town, zip).
    private func updateSearchPlace() async {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 3, !looksLikeFoodItem(query) else {
            searchPlace = nil
            isGeocoding = false
            return
        }
        isGeocoding = true
        try? await Task.sleep(nanoseconds: 450_000_000) // wait for the user to stop typing
        guard !Task.isCancelled else { return }

        let place = await geocodePlace(query)
        guard !Task.isCancelled else { return }
        searchPlace = place
        if place != nil { await geocodePantryLinkAddressesIfNeeded() }
        isGeocoding = false
    }

    /// Skip geocoding when the text is clearly a food item (e.g. "rice"), so we don't
    /// show pantries near an unrelated town with the same name.
    private func looksLikeFoodItem(_ query: String) -> Bool {
        let q = query.lowercased()
        return pantryLinkPantries.contains { pantry in
            pantry.stock?.contains { $0.name.lowercased() == q || $0.type.lowercased() == q } ?? false
        }
    }

    private func geocodePlace(_ query: String) async -> SearchPlace? {
        // Bias results toward where the user is (or New Jersey if location is unknown)
        let center = locationManager.lastKnownLocation
            ?? CLLocationCoordinate2D(latitude: 40.22, longitude: -74.76)
        let region = CLCircularRegion(center: center, radius: 300_000, identifier: "search-bias")

        guard let placemarks = try? await CLGeocoder().geocodeAddressString(query, in: region, preferredLocale: Locale(identifier: "en_US")),
              let placemark = placemarks.first,
              let location = placemark.location else { return nil }

        // Only treat it as a place search if it resolved to an area (city, town, county, zip),
        // not a random street or business that happens to contain the word.
        guard placemark.thoroughfare == nil,
              placemark.locality != nil || placemark.postalCode != nil
                || placemark.subAdministrativeArea != nil else { return nil }

        let name = placemark.locality ?? placemark.postalCode ?? placemark.subAdministrativeArea ?? query
        let label = [name, placemark.administrativeArea].compactMap { $0 }.joined(separator: ", ")
        return SearchPlace(label: label, location: location)
    }

    /// PantryLink pantries only store a text address, so geocode each one once and cache it.
    private func geocodePantryLinkAddressesIfNeeded() async {
        for pantry in pantryLinkPantries where pantryLinkCoordinates[pantry.id] == nil {
            guard let address = pantry.address, !address.isEmpty,
                  let location = try? await CLGeocoder().geocodeAddressString(address).first?.location
            else { continue }
            pantryLinkCoordinates[pantry.id] = location
        }
    }

    /// Opens Apple Maps showing pantries around the searched place (or the user).
    private func openPantrySearchInMaps() {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        PantryMapsLauncher.openPantries(
            near: searchPlace?.location.coordinate ?? (query.isEmpty ? locationManager.lastKnownLocation : nil),
            placeName: query
        )
    }

    // Load pantries from both API and Google Sheets
    private func loadPantries() async {
        isLoading = true
        loadFailed = false
        do {
            // Load PantryLink pantries from API
            let response = try await viewModel.getStreams()
            pantryLinkPantries = response.pantries

            // Get Google Sheet pantries from LocationManager
            let allGooglePantries = locationManager.knownNJPantries

            // Drop sheet entries that are really a PantryLink pantry (matched by
            // address or by a normalized name), so each pantry only shows once.
            let linkPantries = pantryLinkPantries
            googleSheetPantries = allGooglePantries.filter { mapItem in
                mapItem.name != nil && !linkPantries.contains { pantry in
                    PantryMatching.isSamePantry(mapItem, pantry,
                                                pantryLocation: locationManager.pantryLinkLocation(for: pantry))
                }
            }

            isLoading = false
        } catch {
            loadFailed = true
            isLoading = false
        }
    }

    // Extract zip code from address string
    private func extractZipCode(from address: String) -> String {
        // Look for 5-digit zip code pattern
        let zipPattern = "\\b\\d{5}\\b"
        if let range = address.range(of: zipPattern, options: .regularExpression) {
            return String(address[range])
        }
        return ""
    }
}

// Small "4.2 mi away" label shown above nearby results
struct DistanceLabel: View {
    let miles: Double

    var body: some View {
        Label(miles < 0.1 ? "Less than 0.1 mi away" : String(format: "%.1f mi away", miles),
              systemImage: "location.circle.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(PL.accent)
            .padding(.leading, PL.spacingXS)
    }
}

// Helper view to display a single pantry in search results
struct PantrySearchCard: View {
    let pantry: Pantry
    let searchText: String
    let matchingItems: [PantryItem]
    let onTap: () -> Void

    // Show matching items if search found items, otherwise show top 3 items
    var displayItems: [PantryItem] {
        if !matchingItems.isEmpty {
            // Show up to 3 matching items
            return Array(matchingItems.prefix(3))
        } else {
            // Show top 3 items as default
            guard let stock = pantry.stock, !stock.isEmpty else { return [] }
            return Array(stock.prefix(3))
        }
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: PL.spacingXS) {
                StockItemView(
                    pantryName: pantry.name,
                    topItems: displayItems,
                    pantryAddress: pantry.address
                )

                // Show indicator if items were matched by search
                if !matchingItems.isEmpty && !searchText.isEmpty {
                    HStack(spacing: PL.spacingXS) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(PL.good)
                            .accessibilityHidden(true)
                        Text("Has \(matchingItems.count) matching item\(matchingItems.count == 1 ? "" : "s")")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PL.good)
                        Spacer()
                    }
                    .padding(.horizontal, PL.spacingM)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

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
                            Text(mapItem.name ?? "Unknown Pantry")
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
                    // Name
                    Text(mapItem.name ?? "Unknown Pantry")
                        .font(.title2.bold())
                        .foregroundStyle(.primary)

                    // Address Section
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

                    // Phone Section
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

                    // Website Section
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

                    // Info note
                    PLCard {
                        VStack(alignment: .leading, spacing: PL.spacingS) {
                            Label("Not on PantryLink yet", systemImage: "info.circle")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text("This pantry hasn't listed its food yet, so we can't show what's in stock. You can call ahead or stop by to see what they have.")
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

#Preview {
    SearchPantryView()
}
