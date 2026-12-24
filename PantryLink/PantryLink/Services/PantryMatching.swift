//
//  PantryMatching.swift
//  PantryLink
//
//  Detects when a Google Sheet pantry is the same place as a PantryLink pantry,
//  even if the names are written differently (e.g. "JFCS - Jewish Family & Children's
//  Services" vs "Jewish Family and Children Services").
//

import Foundation
import MapKit
import Contacts

enum PantryMatching {

    /// True if `mapItem` (from the Google Sheet) looks like any of the PantryLink pantries.
    static func isListedOnPantryLink(_ mapItem: MKMapItem, pantryLinkPantries: [Pantry]) -> Bool {
        pantryLinkPantries.contains { isSamePantry(mapItem, $0) }
    }

    /// - Parameter pantryLocation: the PantryLink pantry's geocoded address, if known.
    static func isSamePantry(_ mapItem: MKMapItem, _ pantry: Pantry, pantryLocation: CLLocation? = nil) -> Bool {
        // 0. Practically the same spot on the map.
        if let pantryLocation, let itemLocation = mapItem.placemark.location,
           itemLocation.distance(from: pantryLocation) < 60 {
            return true
        }

        // 1. Same street number + same zip code => same building.
        if let sheetZip = mapItem.placemark.postalCode.flatMap(firstZip),
           let sheetNumber = houseNumber(sheetStreet(mapItem)),
           let address = pantry.address,
           let linkZip = firstZip(address),
           let linkNumber = houseNumber(address),
           sheetZip == linkZip, sheetNumber == linkNumber {
            return true
        }

        // 2. Names match once punctuation, "&", filler words, etc. are normalized.
        //    Common names ("St. Mary's Food Pantry") exist in many towns, so never
        //    merge by name when both zip codes are known and they differ.
        guard let sheetName = mapItem.name else { return false }
        if let sheetZip = mapItem.placemark.postalCode.flatMap(firstZip),
           let linkZip = pantry.address.flatMap(firstZip),
           sheetZip != linkZip {
            return false
        }
        let a = nameTokens(sheetName), b = nameTokens(pantry.name)
        guard !a.isEmpty, !b.isEmpty else { return false }
        if a == b { return true }

        // One name fully contains the other (e.g. "JFCS Jewish Family..." vs "Jewish Family...")
        let smaller = a.count <= b.count ? a : b, larger = a.count <= b.count ? b : a
        if smaller.count >= 2 && smaller.isSubset(of: larger) { return true }

        // Mostly the same words
        let overlap = Double(a.intersection(b).count) / Double(a.union(b).count)
        return overlap >= 0.75
    }

    /// Two map results (e.g. an Apple Maps result and a Google Sheet row) for the same pantry.
    static func isSamePlace(_ a: MKMapItem, _ b: MKMapItem) -> Bool {
        guard let la = a.placemark.location, let lb = b.placemark.location else { return false }
        let meters = la.distance(from: lb)
        if meters < 40 { return true }
        guard meters < 250, let na = a.name, let nb = b.name else { return false }
        let ta = nameTokens(na), tb = nameTokens(nb)
        guard !ta.isEmpty, !tb.isEmpty else { return false }
        return Double(ta.intersection(tb).count) / Double(min(ta.count, tb.count)) >= 0.5
    }

    // MARK: - Helpers

    private static let fillerWords: Set<String> = [
        "the", "of", "and", "inc", "llc", "a", "at", "for", "in", "nj", "new", "jersey",
    ]

    private static func nameTokens(_ name: String) -> Set<String> {
        let cleaned = name.lowercased()
            .replacingOccurrences(of: "&", with: " and ")
            .replacingOccurrences(of: "'s", with: "")
            .replacingOccurrences(of: "’s", with: "")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty && !fillerWords.contains($0) }
            .map { word -> String in
                // Treat simple plurals the same ("services" == "service", "children" kept)
                word.count > 3 && word.hasSuffix("s") ? String(word.dropLast()) : word
            }
        return Set(cleaned)
    }

    private static func sheetStreet(_ mapItem: MKMapItem) -> String {
        mapItem.placemark.postalAddress?.street ?? mapItem.placemark.thoroughfare ?? ""
    }

    private static func firstZip(_ text: String) -> String? {
        guard let r = text.range(of: "\\b\\d{5}\\b", options: .regularExpression) else { return nil }
        return String(text[r])
    }

    /// Leading street number, e.g. "356" from "356 Skillman Rd".
    private static func houseNumber(_ street: String) -> String? {
        let trimmed = street.trimmingCharacters(in: .whitespaces)
        guard let r = trimmed.range(of: "^\\d+[a-zA-Z]?\\b", options: .regularExpression) else { return nil }
        return String(trimmed[r]).lowercased()
    }
}
