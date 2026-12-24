import Foundation

enum API {
    /// To test against another server, add the launch argument
    /// "-API_BASE_URL http://localhost:3000" to the Xcode scheme. Debug builds only.
    static let baseURL: URL = {
        #if DEBUG
        if let override = UserDefaults.standard.string(forKey: "API_BASE_URL"), let url = URL(string: override) {
            return url
        }
        #endif
        return URL(string: "https://yellow-team.onrender.com")!
    }()

    private struct PantryList: Decodable {
        let pantries: [Pantry]
    }

    static func pantries() async throws -> [Pantry] {
        let (data, response) = try await URLSession.shared.data(from: baseURL.appending(path: "pantry/"))
        try check(response)
        return try JSONDecoder().decode(PantryList.self, from: data).pantries
    }

    static func registerDevice(_ body: [String: Any]) async throws {
        var request = URLRequest(url: baseURL.appending(path: "device/register"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (_, response) = try await URLSession.shared.data(for: request)
        try check(response)
    }

    private static func check(_ response: URLResponse) throws {
        guard let status = (response as? HTTPURLResponse)?.statusCode, 200..<300 ~= status else {
            throw URLError(.badServerResponse)
        }
    }
}
