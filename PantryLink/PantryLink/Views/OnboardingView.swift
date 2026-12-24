import SwiftUI

/// Shown once. One idea per page, large text, one clearly labeled button.
struct OnboardingView: View {
    let onFinish: () -> Void

    @EnvironmentObject private var alerts: AlertSettings
    @State private var pageIndex = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Page {
        let icon: String
        let title: LocalizedStringKey
        let message: LocalizedStringKey
    }

    private let pages = [
        Page(
            icon: "mappin.and.ellipse",
            title: "Find food near you",
            message: "See the food pantries closest to you, with directions and phone numbers. We'll ask to use your location to find them."
        ),
        Page(
            icon: "heart.fill",
            title: "Save your pantries",
            message: "Tap the heart on a pantry to save it. You don't need an account."
        ),
        Page(
            icon: "bell.fill",
            title: "Know when there's news",
            message: "Get an alert when a pantry you saved, or one within 10 miles, posts an update. You can turn alerts off at any time."
        ),
    ]

    private var isLastPage: Bool { pageIndex == pages.count - 1 }

    var body: some View {
        VStack(spacing: PL.spacingL) {
            TabView(selection: $pageIndex) {
                ForEach(pages.indices, id: \.self) { index in
                    pageView(pages[index]).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: PL.spacingS) {
                ForEach(pages.indices, id: \.self) { index in
                    Circle()
                        .fill(index == pageIndex ? PL.accent : Color(.systemFill))
                        .frame(width: 10, height: 10)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(pageIndex + 1) of \(pages.count)")

            PLPrimaryButton(title: isLastPage ? "Get Started" : "Next", action: advance)
                .frame(maxWidth: 500)
                .padding(.horizontal, PL.spacingXL)
                .padding(.bottom, PL.spacingXL)
        }
        .background(PL.background.ignoresSafeArea())
    }

    private func pageView(_ page: Page) -> some View {
        ScrollView {
            VStack(spacing: PL.spacingL) {
                Image(systemName: page.icon)
                    .font(.system(size: 72))
                    .foregroundStyle(PL.accent)
                    .accessibilityHidden(true)
                Text(page.title)
                    .font(.largeTitle.bold())
                Text(page.message)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, PL.spacingXL)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical) { height, _ in height }
            .accessibilityElement(children: .combine)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func advance() {
        if isLastPage {
            Task {
                await alerts.requestPermission()
                onFinish()
            }
        } else {
            withAnimation(reduceMotion ? nil : .default) { pageIndex += 1 }
        }
    }
}

#Preview {
    OnboardingView(onFinish: {})
        .environmentObject(AlertSettings.shared)
}
