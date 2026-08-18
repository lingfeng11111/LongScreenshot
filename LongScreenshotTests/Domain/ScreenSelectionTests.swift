import XCTest
@testable import LongScreenshot

final class ScreenSelectionTests: XCTestCase {
    func testNonContiguousNegativeOriginDisplaysRemainDistinct() {
        let left = DisplaySnapshot(
            displayID: 11,
            globalFrame: CGRect(x: -1920, y: 240, width: 1920, height: 1080),
            scale: 1,
            colorSpaceIdentifierOrLabel: "sRGB"
        )
        let below = DisplaySnapshot(
            displayID: 12,
            globalFrame: CGRect(x: 0, y: -900, width: 1440, height: 900),
            scale: 2,
            colorSpaceIdentifierOrLabel: "Display P3"
        )

        XCTAssertEqual(left.globalFrame.origin, CGPoint(x: -1920, y: 240))
        XCTAssertEqual(below.globalFrame.origin, CGPoint(x: 0, y: -900))
        XCTAssertNotEqual(left.displayID, below.displayID)
        XCTAssertEqual(left.pointSize, CGSize(width: 1920, height: 1080))
        XCTAssertEqual(below.pointSize, CGSize(width: 1440, height: 900))
    }

    func testBottomLeftPointsConvertToTopLeftPixelsAtTwoX() {
        let display = DisplaySnapshot(
            displayID: 42,
            globalFrame: CGRect(x: -1920, y: 200, width: 1920, height: 1080),
            scale: 2,
            colorSpaceIdentifierOrLabel: "Display P3"
        )

        let result = ScreenSelectionGeometry.selection(
            for: display,
            localStart: CGPoint(x: 100, y: 100),
            localEnd: CGPoint(x: 500, y: 300)
        )

        XCTAssertEqual(result?.localPointRect, CGRect(x: 100, y: 100, width: 400, height: 200))
        XCTAssertEqual(
            result?.displayLocalPixelRect,
            DisplayLocalPixelRect(x: 200, y: 1560, width: 800, height: 400)
        )
    }

    func testOneXConversionUsesDisplayLocalTopLeftOrigin() {
        let display = DisplaySnapshot(
            displayID: 7,
            globalFrame: CGRect(x: 20, y: -100, width: 800, height: 600),
            scale: 1,
            colorSpaceIdentifierOrLabel: "sRGB"
        )

        let result = ScreenSelectionGeometry.selection(
            for: display,
            localStart: CGPoint(x: 80, y: 120),
            localEnd: CGPoint(x: 280, y: 320)
        )

        XCTAssertEqual(
            result?.displayLocalPixelRect,
            DisplayLocalPixelRect(x: 80, y: 280, width: 200, height: 200)
        )
    }

    func testReverseDragNormalizesToTheSameRect() {
        let display = makeDisplay()

        let forward = ScreenSelectionGeometry.selection(
            for: display,
            localStart: CGPoint(x: 100, y: 120),
            localEnd: CGPoint(x: 420, y: 360)
        )
        let reverse = ScreenSelectionGeometry.selection(
            for: display,
            localStart: CGPoint(x: 420, y: 360),
            localEnd: CGPoint(x: 100, y: 120)
        )

        XCTAssertEqual(forward, reverse)
    }

    func testLocalDragClampsToOneDisplayBounds() {
        let display = makeDisplay()

        let result = ScreenSelectionGeometry.selection(
            for: display,
            localStart: CGPoint(x: -100, y: -100),
            localEnd: CGPoint(x: 2000, y: 2000)
        )

        XCTAssertEqual(
            result?.localPointRect,
            CGRect(origin: .zero, size: display.pointSize)
        )
        XCTAssertEqual(result?.displayID, display.displayID)
    }

    func testGlobalDragCannotCrossDisplayBoundary() {
        let display = makeDisplay()

        let result = ScreenSelectionGeometry.selection(
            for: display,
            globalStart: CGPoint(x: display.globalFrame.minX + 100, y: display.globalFrame.minY + 100),
            globalEnd: CGPoint(x: display.globalFrame.maxX + 1, y: display.globalFrame.minY + 200)
        )

        XCTAssertNil(result)
    }

    func testPixelEdgesFloorMinAndCeilMaxWithoutShrinkingCoverage() {
        let display = DisplaySnapshot(
            displayID: 8,
            globalFrame: CGRect(x: 0, y: 0, width: 100, height: 100),
            scale: 2,
            colorSpaceIdentifierOrLabel: "sRGB"
        )
        let pointRect = CGRect(x: 1.1, y: 2.2, width: 2.1, height: 2.2)

        XCTAssertEqual(
            ScreenSelectionGeometry.displayLocalPixelRect(
                for: pointRect,
                display: display
            ),
            DisplayLocalPixelRect(x: 2, y: 191, width: 5, height: 5)
        )
    }

    func testDirectPixelConversionStandardizesAndClampsOutOfBoundsRect() {
        let display = DisplaySnapshot(
            displayID: 1,
            globalFrame: CGRect(x: 0, y: 0, width: 100, height: 80),
            scale: 2,
            colorSpaceIdentifierOrLabel: "test"
        )

        let pixelRect = ScreenSelectionGeometry.displayLocalPixelRect(
            for: CGRect(x: 120, y: 60, width: -140, height: -20),
            display: display
        )

        XCTAssertEqual(pixelRect.x, 0)
        XCTAssertEqual(pixelRect.y, 40)
        XCTAssertEqual(pixelRect.width, 200)
        XCTAssertEqual(pixelRect.height, 40)
        XCTAssertGreaterThanOrEqual(pixelRect.x, 0)
        XCTAssertGreaterThanOrEqual(pixelRect.y, 0)
        XCTAssertLessThanOrEqual(pixelRect.maxX, 200)
        XCTAssertLessThanOrEqual(pixelRect.maxY, 160)
    }

    func testMinimumSelectionThresholdRejectsJustBelowAndAcceptsExactSize() {
        let display = makeDisplay()
        let threshold = ScreenSelectionGeometry.defaultMinimumSideLength

        XCTAssertNil(
            ScreenSelectionGeometry.selection(
                for: display,
                localStart: .zero,
                localEnd: CGPoint(x: threshold - 0.01, y: threshold)
            )
        )
        XCTAssertNotNil(
            ScreenSelectionGeometry.selection(
                for: display,
                localStart: .zero,
                localEnd: CGPoint(x: threshold, y: threshold)
            )
        )
    }

    func testSelectionFreezesDisplayMetadata() throws {
        let display = DisplaySnapshot(
            displayID: 99,
            globalFrame: CGRect(x: -10, y: -20, width: 400, height: 300),
            scale: 2,
            colorSpaceIdentifierOrLabel: "CGColorSpace.DisplayP3"
        )

        let result = try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: display,
                localStart: CGPoint(x: 20, y: 20),
                localEnd: CGPoint(x: 80, y: 80)
            )
        )

        XCTAssertEqual(result.displayID, 99)
        XCTAssertEqual(result.globalFrame, display.globalFrame)
        XCTAssertEqual(result.pointSize, display.pointSize)
        XCTAssertEqual(result.scale, 2)
        XCTAssertEqual(result.colorSpaceIdentifierOrLabel, "CGColorSpace.DisplayP3")
    }

    private func makeDisplay() -> DisplaySnapshot {
        DisplaySnapshot(
            displayID: 1,
            globalFrame: CGRect(x: -400, y: 100, width: 1200, height: 800),
            scale: 2,
            colorSpaceIdentifierOrLabel: "sRGB"
        )
    }
}
