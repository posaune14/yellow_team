import CoreLocation
import Foundation

/// A pantry that is on PantryLink.
struct Pantry: Decodable, Identifiable {
    let id: String
    let name: String
    let address: String?
    let email: String?
    let phoneNumber: String?
    let website: String?
    /// Missing when the server couldn't find the pantry's address on the map.
    let coordinates: Coordinates?
    let stream: [Post]

    struct Coordinates: Decodable {
        let latitude: Double
        let longitude: Double
    }

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case name, address, email, website, coordinates, stream
        case phoneNumber = "phone_number"
    }

    var location: CLLocation? {
        coordinates.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
    }

    /// Newest first.
    var posts: [Post] {
        // The server lists them oldest first, so reversing also settles equal times.
        stream.reversed().sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
    }
}

/// One post in a pantry's stream.
struct Post: Decodable, Identifiable {
    let id: String
    let message: String
    let createdAt: Date?
    /// The date as text, for old posts whose date can't be read.
    let dateText: String

    enum CodingKeys: String, CodingKey {
        case id, message, date
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        message = try values.decode(String.self, forKey: .message)
        dateText = try values.decodeIfPresent(String.self, forKey: .date) ?? ""
        createdAt = try values.decodeIfPresent(String.self, forKey: .createdAt)
            .flatMap { try? Date($0, strategy: .iso8601) }
            ?? Self.oldDateFormat.date(from: dateText)
        // Posts from before 2.0 may not have an id yet.
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? "\(dateText)-\(message)"
    }

    /// Servers before 2.0 only send text such as "11/29/2026 02:32 PM", in UTC.
    private static let oldDateFormat: DateFormatter = {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = .gmt
        format.dateFormat = "MM/dd/yyyy hh:mm a"
        return format
    }()

    /// Such as "2 days ago".
    var displayDate: String {
        createdAt?.formatted(.relative(presentation: .named)) ?? dateText
    }
}
