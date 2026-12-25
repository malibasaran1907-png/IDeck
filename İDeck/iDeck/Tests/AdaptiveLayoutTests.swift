import XCTest
@testable import iDeck

final class AdaptiveLayoutTests: XCTestCase {
    func testCompactIPhone13UsesNavigationStack() {
        // iPhone 13 portrait (390x844)
        let portrait = AdaptiveLayoutMetrics(
            isRegularHorizontal: false,
            viewportSize: CGSize(width: 390, height: 844)
        )
        XCTAssertEqual(portrait.mode, .compactPhone)
        XCTAssertTrue(portrait.mode.usesNavigationStack)
        XCTAssertFalse(portrait.mode.usesNavigationSplitView)
        XCTAssertFalse(portrait.isLandscape)

        // iPhone 13 landscape (844x390, compact horizontal size class)
        let landscape = AdaptiveLayoutMetrics(
            isRegularHorizontal: false,
            viewportSize: CGSize(width: 844, height: 390)
        )
        XCTAssertEqual(landscape.mode, .compactPhone)
        XCTAssertTrue(landscape.mode.usesNavigationStack)
        XCTAssertTrue(landscape.isLandscape)
    }

    func testIPadAirM5FullScreenUsesNavigationSplitView() {
        // iPad Air landscape (1180x820, regular horizontal size class)
        let padLandscape = AdaptiveLayoutMetrics(
            isRegularHorizontal: true,
            viewportSize: CGSize(width: 1180, height: 820)
        )
        XCTAssertEqual(padLandscape.mode, .regularPad)
        XCTAssertTrue(padLandscape.mode.usesNavigationSplitView)
        XCTAssertFalse(padLandscape.mode.usesNavigationStack)
        XCTAssertTrue(padLandscape.isLandscape)

        // iPad Air portrait (820x1180, regular horizontal size class)
        let padPortrait = AdaptiveLayoutMetrics(
            isRegularHorizontal: true,
            viewportSize: CGSize(width: 820, height: 1180)
        )
        XCTAssertEqual(padPortrait.mode, .regularPad)
        XCTAssertTrue(padPortrait.mode.usesNavigationSplitView)
        XCTAssertFalse(padPortrait.isLandscape)
    }

    func testIPadCompactSlideOverFallsBackToNavigationStack() {
        let slideOver = AdaptiveLayoutMetrics(
            isRegularHorizontal: false,
            viewportSize: CGSize(width: 375, height: 820)
        )
        XCTAssertEqual(slideOver.mode, .compactPhone)
        XCTAssertTrue(slideOver.mode.usesNavigationStack)
    }
}
