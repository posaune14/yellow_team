//
//  PantryMapsLauncher.swift
//  PantryLink
//
//  Opens Apple Maps showing food pantries around a specific place (not just the
//  user's current location).
//
//  1. Preferred: search with MapKit for pantries in that area ourselves, then open
//     Maps with those results pinned and the map centered on the area.
//  2. Fallback (no results): open Apple's unified map URL
//     https://maps.apple.com/search?query=…&center=lat,lon&span=…
//     which runs the search around `center` instead of the user's location.
//

import Foundation
import MapKit
import UIKit

enum PantryMapsLauncher {

    /// Size of the area to show/search (~25 miles across).
    private static let spanDegrees: CLLocationDegrees = 0.35

    /// Opens Maps with pantries around `center`. If `center` is nil, tries to geocode
    /// `placeName`; if that also fails, Maps searches around the user.
    @MainActor
    static func openPantries(near center: CLLocationCoordinate2D?, placeName: String? = nil) {
        Task { @MainActor in
            var coordinate = center
            if coordinate == nil, let placeName, !placeName.isEmpty {
                coordinate = try? await CLGeocoder().geocodeAddressString(placeName).first?.location?.coordinate
            }
            guard let coordinate else {
                openURL(query: "food pantry", center: nil)
                return
            }

            let region = MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: spanDegrees, longitudeDelta: spanDegrees)
            )
            let pantries = await searchPantries(in: region)

            if pantries.isEmpty {
                openURL(query: "food pantry", center: coordinate)
            } else {
                MKMapItem.openMaps(with: pantries, launchOptions: [
                    MKLaunchOptionsMapCenterKey: NSValue(mkCoordinate: region.center),
                    MKLaunchOptionsMapSpanKey: NSValue(mkCoordinateSpan: region.span),
                ])
            }
        }
    }

    /// Opens Maps with a plain text search, for addresses we can't place ourselves.
    static func openSearch(for text: String) {
        openURL(query: text, center: nil)
    }

    private static func searchPantries(in region: MKCoordinateRegion) async -> [MKMapItem] {
        var found: [MKMapItem] = []
        for query in ["food pantry", "food bank"] {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = region
            request.resultTypes = .pointOfInterest
            guard let response = try? await MKLocalSearch(request: request).start() else { continue }
            for item in response.mapItems {
                if let category = item.pointOfInterestCategory,
                   category == .restaurant || category == .foodMarket || category == .store {
                    continue
                }
                // Skip duplicates returned by both queries
                if !found.contains(where: { PantryMatching.isSamePlace($0, item) }) {
                    found.append(item)
                }
            }
        }
        return found
    }

    /// Apple's unified map URL: searches `query` around `center` (or the user if nil).
    private static func openURL(query: String, center: CLLocationCoordinate2D?) {
        var components = URLComponents(string: "https://maps.apple.com/search")!
        var items = [URLQueryItem(name: "query", value: query)]
        if let center {
            items.append(URLQueryItem(name: "center", value: "\(center.latitude),\(center.longitude)"))
            items.append(URLQueryItem(name: "span", value: "\(spanDegrees),\(spanDegrees)"))
            // Older Maps versions understand these instead
            items.append(URLQueryItem(name: "q", value: query))
            items.append(URLQueryItem(name: "sll", value: "\(center.latitude),\(center.longitude)"))
            items.append(URLQueryItem(name: "ll", value: "\(center.latitude),\(center.longitude)"))
        }
        components.queryItems = items
        if let url = components.url { UIApplication.shared.open(url) }
    }
}
