import CoreLocation
import SwiftUI

/// Second tab: posts from pantries, newest first.
struct StreamView: View {
    @EnvironmentObject private var store: PantryStore
    @EnvironmentObject private var alerts: AlertSettings
    @ObservedObject private var location = LocationManager.shared
    @State private var filter = Filter.forYou

    private enum Filter {
        case forYou, all
    }

    private struct Item: Identifiable {
        let pantry: Pantry
        let post: Post
        var id: String { "\(pantry.id)-\(post.id)" }
    }

    private var items: [Item] {
        store.pantries
            .filter { filter == .all || alerts.isFavorite($0.id) || isNearby($0) }
            .flatMap { pantry in pantry.stream.map { Item(pantry: pantry, post: $0) } }
            .sorted { ($0.post.createdAt ?? .distantPast) > ($1.post.createdAt ?? .distantPast) }
    }

    private func isNearby(_ pantry: Pantry) -> Bool {
        guard let user = location.lastKnownLocation, let place = location.pantryLinkLocation(for: pantry) else { return false }
        let meters = place.distance(from: CLLocation(latitude: user.latitude, longitude: user.longitude))
        return meters <= AlertSettings.nearbyMiles * 1609.344
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PL.spacingM) {
                    Picker("Show posts from", selection: $filter) {
                        Text("Saved & nearby").tag(Filter.forYou)
                        Text("All").tag(Filter.all)
                    }
                    .pickerStyle(.segmented)

                    content
                }
                .padding(PL.spacingM)
                .frame(maxWidth: 800)
                .frame(maxWidth: .infinity)
            }
            .background(PL.background.ignoresSafeArea())
            .navigationTitle("Stream")
            .refreshable { await store.load() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !store.hasLoaded {
            if store.loadFailed {
                PLEmptyState(
                    icon: "wifi.slash",
                    title: "We couldn't load the stream",
                    message: "Please check your internet connection and try again.",
                    actionTitle: "Try Again",
                    action: { Task { await store.load() } }
                )
            } else {
                PLLoadingView(message: "Loading posts...")
            }
        } else if items.isEmpty {
            if filter == .forYou {
                PLEmptyState(
                    icon: "heart",
                    title: "Nothing here yet",
                    message: "Posts from pantries you save, or that are within 10 miles, show up here.",
                    actionTitle: "Show All Posts",
                    action: { filter = .all }
                )
            } else {
                PLEmptyState(icon: "megaphone", title: "No posts yet", message: "Please check back soon.")
            }
        } else {
            LazyVStack(spacing: PL.spacingM) {
                ForEach(items) { item in
                    NavigationLink {
                        PantryDetailView(pantryID: item.pantry.id)
                    } label: {
                        PostCard(post: item.post, pantryName: item.pantry.name)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
