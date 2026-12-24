import SwiftUI

struct PostCard: View {
    let post: Post
    /// Left out on the pantry's own page.
    var pantryName: String? = nil

    var body: some View {
        PLCard {
            VStack(alignment: .leading, spacing: PL.spacingS) {
                if let pantryName {
                    Text(pantryName).font(.headline)
                }
                Text(post.message)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                Text(post.displayDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
    }
}
