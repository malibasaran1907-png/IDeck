import SwiftUI

/// Primary adaptive presentation modes for universal iPhone & iPad Gaming Mode.
public enum GamingLayoutMode: String, Equatable, Sendable {
    /// Compact width (iPhone 13 portrait/compact landscape, iPad Slide Over): uses `NavigationStack`.
    case compactPhone = "Compact Gaming Mode (iPhone)"
    /// Regular width (iPad Air M5 full-screen landscape/portrait, regular-width viewports): uses `NavigationSplitView`.
    case regularPad = "Full-Screen Gaming Mode (iPad)"

    public var usesNavigationSplitView: Bool {
        self == .regularPad
    }

    public var usesNavigationStack: Bool {
        self == .compactPhone
    }
}

/// Pure, testable layout sizing metrics driven by SwiftUI size classes and viewport dimensions.
public struct AdaptiveLayoutMetrics: Equatable, Sendable {
    public let mode: GamingLayoutMode
    public let isLandscape: Bool
    public let viewportSize: CGSize

    public init(horizontalSizeClass: UserInterfaceSizeClass?, viewportSize: CGSize) {
        self.viewportSize = viewportSize
        self.isLandscape = viewportSize.width >= viewportSize.height
        self.mode = Self.resolveMode(
            isRegularHorizontal: horizontalSizeClass == .regular,
            viewportWidth: viewportSize.width
        )
    }

    public init(isRegularHorizontal: Bool, viewportSize: CGSize) {
        self.viewportSize = viewportSize
        self.isLandscape = viewportSize.width >= viewportSize.height
        self.mode = Self.resolveMode(
            isRegularHorizontal: isRegularHorizontal,
            viewportWidth: viewportSize.width
        )
    }

    public static func resolveMode(isRegularHorizontal: Bool, viewportWidth: CGFloat) -> GamingLayoutMode {
        if isRegularHorizontal && viewportWidth >= 680 {
            return .regularPad
        }
        return .compactPhone
    }

    public var isCompact: Bool {
        mode == .compactPhone
    }

    public var contentHorizontalPadding: CGFloat {
        isCompact ? 14 : 26
    }

    public var sectionSpacing: CGFloat {
        isCompact ? 20 : 28
    }

    public var carouselCardWidth: CGFloat {
        if isCompact {
            return isLandscape ? 156 : 148
        }
        return 204
    }

    public var carouselCardHeight: CGFloat {
        if isCompact {
            return isLandscape ? 198 : 196
        }
        return 264
    }

    public var gridMinimumItemWidth: CGFloat {
        if isCompact {
            return isLandscape ? 150 : 146
        }
        return 192
    }

    public var gridCardHeight: CGFloat {
        isCompact ? 204 : 254
    }

    public var heroCoverWidth: CGFloat {
        isCompact ? 96 : 144
    }

    public var heroCoverHeight: CGFloat {
        isCompact ? 128 : 192
    }

    public var detailCoverWidth: CGFloat {
        isCompact ? 116 : 176
    }

    public var detailCoverHeight: CGFloat {
        isCompact ? 156 : 236
    }

    public var touchControlSizeMultiplier: CGFloat {
        isCompact ? 0.92 : 1.15
    }
}

private struct AdaptiveLayoutMetricsKey: EnvironmentKey {
    static let defaultValue = AdaptiveLayoutMetrics(
        isRegularHorizontal: false,
        viewportSize: CGSize(width: 390, height: 844)
    )
}

public extension EnvironmentValues {
    var adaptiveLayout: AdaptiveLayoutMetrics {
        get { self[AdaptiveLayoutMetricsKey.self] }
        set { self[AdaptiveLayoutMetricsKey.self] = newValue }
    }
}
