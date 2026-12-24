import Foundation

/// The pantries on PantryLink and their posts, shared by every screen.
@MainActor
final class PantryStore: ObservableObject {
    static let shared = PantryStore()

    @Published private(set) var pantries: [Pantry] = []
    @Published private(set) var hasLoaded = false
    @Published private(set) var loadFailed = false

    private var currentLoad: Task<Void, Never>?

    private init() {}

    func pantry(id: String) -> Pantry? {
        pantries.first { $0.id == id }
    }

    /// Gets the latest pantries. If a load is already running, waits for that one.
    /// Keeps showing the old pantries if this fails.
    func load() async {
        if let currentLoad { return await currentLoad.value }
        let load = Task {
            do {
                pantries = try await API.pantries()
                hasLoaded = true
                loadFailed = false
            } catch {
                loadFailed = true
            }
        }
        currentLoad = load
        await load.value
        currentLoad = nil
    }
}
