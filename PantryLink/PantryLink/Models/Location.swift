//
//  Location.swift
//  PantryLink
//
//  Created by Michael Youtz on 10/1/25.
//

import Foundation
import CoreLocation
import MapKit
import SwiftUI
import Contacts

/// Identifiable wrapper so MKMapItem can drive .sheet(item:) presentations
/// (presenting from optional state with .sheet(isPresented:) shows an empty
/// sheet the first time because the content closure captures stale state).
struct IdentifiableMapItem: Identifiable {
    let id = UUID()
    let mapItem: MKMapItem
}

final class LocationManager: NSObject, CLLocationManagerDelegate, ObservableObject {
    // Singleton instance
    static let shared = LocationManager()
    
    //controls user location
    @Published var lastKnownLocation: CLLocationCoordinate2D?
    @Published var locationReady: Bool = false
    
    //controls authentication
    var manager = CLLocationManager()
    
    @Published var allPantries: [MKMapItem] = [] // Combined list including all known pantries
    @Published var isLoadingPantries: Bool = false
    @Published var pantries: [MKMapItem] = []
    @Published var knownNJPantries: [MKMapItem] = [] // Will be loaded from Google Sheets
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    /// Carousel items that are PantryLink pantries, so tapping them can show live stock.
    @Published var pantryLinkByItem: [ObjectIdentifier: Pantry] = [:]
    /// Geocoded addresses of PantryLink pantries (they only store a text address).
    private var pantryLinkLocations: [String: CLLocation] = [:]
    private var searchGeneration = 0
    
    // Google Sheets CSV URL
    private let googleSheetsCSVURL = "https://docs.google.com/spreadsheets/d/e/2PACX-1vRG9rKjJzcA5N97PkiFC0klgovVbvurx1zZLKqOY3LIP37hc-Pd0_2KOS3RUjmL6hJk0AFueQNKpc81/pub?output=csv"
    
    private func createPantry(name: String, address: String, city: String, state: String, zip: String, phone: String?, website: String?, lat: Double, lon: Double) -> MKMapItem {
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        
        // Create a proper placemark with address info
        var addressDict: [String: Any] = [:]
        addressDict[CNPostalAddressStreetKey] = address
        addressDict[CNPostalAddressCityKey] = city
        addressDict[CNPostalAddressStateKey] = state
        addressDict[CNPostalAddressPostalCodeKey] = zip
        
        let placemark = MKPlacemark(coordinate: coordinate, addressDictionary: addressDict)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = name
        mapItem.phoneNumber = phone
        if let website = website {
            mapItem.url = URL(string: website)
        }
        
        // Debug: Verify placemark has location
        if mapItem.placemark.location == nil {
            print("⚠️ WARNING: Placemark for \(name) has no location!")
        }
        
        return mapItem
    }
    
    // Load pantries from Google Sheets
    func loadPantriesFromGoogleSheets() {
        print("🔄 Loading pantries from Google Sheets...")
        
        guard let url = URL(string: googleSheetsCSVURL) else {
            print("⚠️ Invalid Google Sheets URL")
            return
        }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                print("❌ Error loading Google Sheets: \(error.localizedDescription)")
                return
            }
            
            guard let data = data,
                  let csvString = String(data: data, encoding: .utf8) else {
                print("❌ Failed to convert data to string")
                return
            }
            
            let pantries = self.parseCSV(csvString)
            
            DispatchQueue.main.async {
                self.knownNJPantries = pantries
                print("✅ Loaded \(pantries.count) pantries from Google Sheets")
            }
        }.resume()
    }
    
    // Parse CSV data into MKMapItem array
    private func parseCSV(_ csvString: String) -> [MKMapItem] {
        var pantries: [MKMapItem] = []
        let rows = csvString.components(separatedBy: .newlines)
        
        // Skip header row and empty rows
        for (index, row) in rows.enumerated() {
            if index == 0 || row.trimmingCharacters(in: .whitespaces).isEmpty {
                continue
            }
            
            let columns = parseCSVRow(row)
            
            // Expecting: Name, Address, City, State, ZIP, Phone, Website, Latitude, Longitude
            guard columns.count >= 9 else {
                print("⚠️ Skipping row with insufficient columns: \(row)")
                continue
            }
            
            let name = columns[0].trimmingCharacters(in: .whitespaces)
            let address = columns[1].trimmingCharacters(in: .whitespaces)
            let city = columns[2].trimmingCharacters(in: .whitespaces)
            let state = columns[3].trimmingCharacters(in: .whitespaces)
            let zip = columns[4].trimmingCharacters(in: .whitespaces)
            let phone = columns[5].trimmingCharacters(in: .whitespaces)
            let website = columns[6].trimmingCharacters(in: .whitespaces)
            let latString = columns[7].trimmingCharacters(in: .whitespaces)
            let lonString = columns[8].trimmingCharacters(in: .whitespaces)
            
            // Skip if name is empty
            guard !name.isEmpty else { continue }
            
            // Parse coordinates
            guard let lat = Double(latString), let lon = Double(lonString) else {
                print("⚠️ Invalid coordinates for \(name): lat=\(latString), lon=\(lonString)")
                continue
            }
            
            let phoneValue = phone.isEmpty ? nil : phone
            let websiteValue = website.isEmpty ? nil : website
            
            let pantry = createPantry(
                name: name,
                address: address,
                city: city,
                state: state,
                zip: zip,
                phone: phoneValue,
                website: websiteValue,
                lat: lat,
                lon: lon
            )
            
            pantries.append(pantry)
        }
        
        return pantries
    }
    
    // Parse a single CSV row, handling quoted fields that may contain commas
    private func parseCSVRow(_ row: String) -> [String] {
        var fields: [String] = []
        var currentField = ""
        var insideQuotes = false
        
        for char in row {
            if char == "\"" {
                insideQuotes.toggle()
            } else if char == "," && !insideQuotes {
                fields.append(currentField)
                currentField = ""
            } else {
                currentField.append(char)
            }
        }
        
        // Add the last field
        fields.append(currentField)
        
        return fields
    }
    
    private override init() {
        super.init()
        print("🔵 LocationManager singleton initialized - will request location permission")
        manager.delegate = self
        // Request permission immediately when LocationManager is created
        checkLocationAuthorization()
        // Load pantries from Google Sheets
        loadPantriesFromGoogleSheets()
    }
    
    func checkLocationAuthorization(){
        print("🔵 Checking location authorization status: \(manager.authorizationStatus.rawValue)")
        authorizationStatus = manager.authorizationStatus
        
        switch manager.authorizationStatus{
        case .notDetermined:
            print("📍 Location not determined - requesting permission NOW")
            locationReady = false
            manager.requestWhenInUseAuthorization()
            print("📍 Permission request sent - waiting for user response...")
            
        case .restricted:
            print("⛔️ Location restricted")
            locationReady = false
            
        case .denied:
            print("⛔️ Location denied by user")
            locationReady = false
            
        case .authorizedAlways, .authorizedWhenInUse:
            print("✅ Location authorized - starting location updates")
            locationReady = false // Will be set to true when we get first location
            manager.startUpdatingLocation()
            
        @unknown default:
            print("⚠️ Location service disabled")
            locationReady = false
        }
    }
    
    //when location authorization changes, this function runs to check and save the new location authorization state
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager){
        print("🔄 Location authorization changed to: \(manager.authorizationStatus.rawValue)")
        checkLocationAuthorization()
    }
    
    //updates location
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.first else { return }
        lastKnownLocation = location.coordinate
        
        if !locationReady {
            print("📍 First location received: \(location.coordinate.latitude), \(location.coordinate.longitude)")
            locationReady = true
        }
    }
    
    /// Builds the Home carousel: PantryLink pantries + Google Sheet pantries + Apple Maps
    /// results, with duplicates removed (a PantryLink pantry always wins), sorted by distance.
    func findPantries(){
        guard locationReady, let userLocation = lastKnownLocation else {
            print("Location not ready yet, cannot fetch pantries")
            return
        }

        isLoadingPantries = true
        searchGeneration += 1
        let generation = searchGeneration

        Task { @MainActor in
            // Each source gets a time limit, so one slow source (e.g. a sleepy server)
            // can't keep the whole carousel loading. We use whatever arrived in time.
            async let mapKitTask = withTimeout(Self.sourceTimeout, fallback: [MKMapItem]()) {
                await self.searchMapKit(around: userLocation)
            }
            async let linkTask = withTimeout(Self.sourceTimeout, fallback: [Pantry]()) {
                await self.fetchPantryLinkPantries()
            }
            if self.knownNJPantries.isEmpty {
                self.knownNJPantries = await withTimeout(Self.sourceTimeout, fallback: [MKMapItem]()) {
                    await self.fetchSheetPantries()
                }
            }
            let mapKitResults = await mapKitTask
            let linkPantries = await linkTask
            await withTimeout(Self.geocodeTimeout, fallback: ()) {
                await self.geocodePantryLinkAddresses(linkPantries)
            }

            // A newer search (e.g. "Try Again") started while we were waiting
            guard generation == self.searchGeneration else { return }

            let userCLLocation = CLLocation(latitude: userLocation.latitude, longitude: userLocation.longitude)

            // 1. PantryLink pantries we could place on the map
            var linkItems: [(item: MKMapItem, pantry: Pantry)] = []
            for pantry in linkPantries {
                guard let loc = self.pantryLinkLocations[pantry.id] else { continue }
                let placemark = MKPlacemark(coordinate: loc.coordinate)
                let item = MKMapItem(placemark: placemark)
                item.name = pantry.name
                item.phoneNumber = pantry.phone_number
                if let site = pantry.website { item.url = URL(string: site) }
                linkItems.append((item, pantry))
            }

            func isPantryLink(_ item: MKMapItem) -> Bool {
                linkPantries.contains { PantryMatching.isSamePantry(item, $0, pantryLocation: self.pantryLinkLocations[$0.id]) }
            }

            // 2. Google Sheet pantries that aren't PantryLink pantries
            let sheetItems = self.knownNJPantries.filter { !isPantryLink($0) }

            // 3. Apple Maps results that aren't PantryLink or already in the sheet
            let mapItems = mapKitResults.filter { result in
                !isPantryLink(result) && !sheetItems.contains { PantryMatching.isSamePlace($0, result) }
            }
            self.pantries = mapItems

            // Only keep pantries within reach
            var combined = (linkItems.map(\.item) + sheetItems + mapItems).filter { item in
                guard let loc = item.placemark.location else { return false }
                return loc.distance(from: userCLLocation) <= Self.maxDistanceMeters
            }
            combined.sort {
                ($0.placemark.location?.distance(from: userCLLocation) ?? .greatestFiniteMagnitude)
                    < ($1.placemark.location?.distance(from: userCLLocation) ?? .greatestFiniteMagnitude)
            }

            self.pantryLinkByItem = Dictionary(uniqueKeysWithValues: linkItems.map { (ObjectIdentifier($0.item), $0.pantry) })
            self.allPantries = Array(combined.prefix(20))
            print("Found \(self.allPantries.count) pantries (\(linkItems.count) PantryLink, \(sheetItems.count) sheet, \(mapItems.count) Apple Maps)")
            self.isLoadingPantries = false
        }
    }

    /// Pantries farther than this from the user are not shown on Home.
    static let maxDistanceMeters: CLLocationDistance = 30 * 1609.344
    /// Max time to wait on each data source (Apple Maps, PantryLink server, Google Sheet).
    static let sourceTimeout: Double = 7
    /// Max time to spend placing PantryLink pantries on the map.
    static let geocodeTimeout: Double = 5

    /// Cancels the current search (used when it takes too long).
    func cancelPantrySearch() {
        searchGeneration += 1
        isLoadingPantries = false
    }

    private func searchMapKit(around center: CLLocationCoordinate2D) async -> [MKMapItem] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "food bank, food pantry"
        request.region = MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5))
        guard let response = try? await MKLocalSearch(request: request).start() else { return [] }
        // Remove convenience stores and other food-related places that aren't pantries
        return response.mapItems.filter { item in
            guard let category = item.pointOfInterestCategory else { return true }
            return category != .restaurant && category != .foodMarket
        }
    }

    private func fetchPantryLinkPantries() async -> [Pantry] {
        (try? await StreamViewViewModel().getStreams().pantries) ?? []
    }

    private func fetchSheetPantries() async -> [MKMapItem] {
        guard let url = URL(string: googleSheetsCSVURL),
              let (data, _) = try? await URLSession.shared.data(from: url),
              let csv = String(data: data, encoding: .utf8) else { return [] }
        return parseCSV(csv)
    }

    /// Geocodes each PantryLink pantry's address once and remembers it.
    func geocodePantryLinkAddresses(_ pantries: [Pantry]) async {
        for pantry in pantries where pantryLinkLocations[pantry.id] == nil {
            guard let address = pantry.address, !address.isEmpty,
                  let location = try? await CLGeocoder().geocodeAddressString(address).first?.location
            else { continue }
            pantryLinkLocations[pantry.id] = location
        }
    }

    func pantryLinkLocation(for pantry: Pantry) -> CLLocation? { pantryLinkLocations[pantry.id] }

    func generateSnapshot(for coordinate: CLLocationCoordinate2D, size: CGSize = CGSize(width: 200, height: 200), completion: @escaping (UIImage?) -> Void) {
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: coordinate, span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01))
        options.size = size
        options.scale = UIScreen.main.scale
        
        let snapshotter = MKMapSnapshotter(options: options)
        snapshotter.start { snapshot, error in
            guard let snapshot = snapshot, error == nil else {
                print("Snapshot error: \(error?.localizedDescription ?? "Unknown error")")
                completion(nil)
                return
            }
            //code to get pin on the snapshot
            let image = snapshot.image
            let point = snapshot.point(for: coordinate)

            let format = UIGraphicsImageRendererFormat.default()
            format.scale = image.scale

            let renderer = UIGraphicsImageRenderer(size: image.size, format: format)

            let finalImage = renderer.image { context in
                image.draw(at: .zero)
                let marker = MKMarkerAnnotationView(annotation: nil, reuseIdentifier: nil)
                marker.markerTintColor = .red
                marker.glyphImage = UIImage()
                marker.bounds = CGRect(x: 0, y: 0, width: 12, height: 12)
                let markerRenderer = UIGraphicsImageRenderer(size: marker.bounds.size)
                let markerImage = markerRenderer.image { _ in
                    marker.drawHierarchy(in: marker.bounds, afterScreenUpdates: true)
                }
                
                markerImage.draw(at: point)
            }

            completion(finalImage)
        }
    }
}


/// Lets exactly one of "finished" / "timed out" win in `withTimeout`.
private final class TimeoutOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false
    func claim() -> Bool {
        lock.lock(); defer { lock.unlock() }
        if finished { return false }
        finished = true
        return true
    }
}

/// Runs `operation`, but returns `fallback` if it hasn't finished within `seconds`.
/// (The slow operation is left to finish in the background; its result is ignored.)
func withTimeout<T>(_ seconds: Double, fallback: T, _ operation: @escaping () async -> T) async -> T {
    let once = TimeoutOnce()
    return await withCheckedContinuation { continuation in
        Task {
            let value = await operation()
            if once.claim() { continuation.resume(returning: value) }
        }
        Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if once.claim() { continuation.resume(returning: fallback) }
        }
    }
}
