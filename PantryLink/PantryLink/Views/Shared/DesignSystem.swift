//
//  DesignSystem.swift
//  PantryLink
//
//  Single source of truth for colors, spacing, and reusable components.
//  Rules the whole app follows:
//   - Only Dynamic Type text styles (.title2, .body, ...) - never fixed sizes,
//     so text scales with the user's accessibility settings.
//   - System backgrounds/labels for automatic dark mode + guaranteed contrast.
//   - Tap targets at least 44pt.
//   - Every async screen has a loading, empty, and error state.
//

import SwiftUI
import UIKit

// MARK: - Theme

enum PL {
    /// Brand accent - used for interactive elements only.
    static let accent = Color("flexibleOrange")

    /// Backgrounds (adapt to dark mode automatically).
    static let background = Color(.systemGroupedBackground)
    static let cardBackground = Color(.secondarySystemGroupedBackground)

    /// Spacing scale.
    static let spacingXS: CGFloat = 4
    static let spacingS: CGFloat = 8
    static let spacingM: CGFloat = 16
    static let spacingL: CGFloat = 24
    static let spacingXL: CGFloat = 32

    static let cornerRadius: CGFloat = 16
    /// Minimum comfortable tap target.
    static let tapTarget: CGFloat = 44
}

// MARK: - Card

/// Standard content card: adapts to dark mode, hugs its content,
/// never uses fixed widths so it works on every screen size.
struct PLCard<Content: View>: View {
    var content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        content()
            .padding(PL.spacingM)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PL.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: PL.cornerRadius))
    }
}

// MARK: - Section header

struct PLSectionHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: PL.spacingXS) {
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(.primary)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Empty / error state

/// Friendly full-width placeholder for "nothing here" and error situations.
struct PLEmptyState: View {
    let icon: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var actionTitle: LocalizedStringKey? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: PL.spacingM) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.body.weight(.semibold))
                        .padding(.horizontal, PL.spacingL)
                        .frame(minHeight: PL.tapTarget)
                }
                .buttonStyle(.borderedProminent)
                .tint(PL.accent)
            }
        }
        .padding(PL.spacingXL)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Loading state

struct PLLoadingView: View {
    var message: LocalizedStringKey = "Loading..."

    var body: some View {
        VStack(spacing: PL.spacingM) {
            ProgressView()
                .controlSize(.large)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(PL.spacingXL)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(message))
    }
}

// MARK: - Buttons

/// Primary filled button: full width, easy to hit, scales with Dynamic Type.
struct PLPrimaryButton: View {
    let title: LocalizedStringKey
    var systemImage: String? = nil
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PL.spacingS) {
                if isLoading {
                    ProgressView()
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.body.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: PL.tapTarget)
        }
        .buttonStyle(.borderedProminent)
        .tint(PL.accent)
        .disabled(isLoading)
    }
}

/// Secondary (outlined) button.
struct PLSecondaryButton: View {
    let title: LocalizedStringKey
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PL.spacingS) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.body.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: PL.tapTarget)
        }
        .buttonStyle(.bordered)
        .tint(PL.accent)
    }
}
