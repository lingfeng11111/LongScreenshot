import XCTest
@testable import LongScreenshot

final class WaitingForScrollFeedbackTests: XCTestCase {
    func testNegativeOriginLayoutKeepsHUDOutsideSelectionAndOnDisplay() throws {
        let display = makeDisplay()
        let result = try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: display,
                localStart: CGPoint(x: 300, y: 300),
                localEnd: CGPoint(x: 500, y: 500)
            )
        )

        let layout = WaitingForScrollFeedbackGeometry.layout(
            for: result,
            hudSize: CGSize(width: 180, height: 36),
            gap: 12
        )

        XCTAssertEqual(layout.display.displayID, 42)
        XCTAssertFalse(layout.usesFallbackPlacement)
        XCTAssertTrue(display.globalFrame.contains(layout.hudGlobalFrame))
        XCTAssertFalse(hasAreaIntersection(
            layout.hudGlobalFrame,
            layout.selectionGlobalFrame
        ))
    }

    func testLayoutClampsHUDToDisplayFrame() throws {
        let display = makeDisplay()
        let result = try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: display,
                localStart: CGPoint(x: 0, y: 0),
                localEnd: CGPoint(x: 120, y: 120)
            )
        )

        let layout = WaitingForScrollFeedbackGeometry.layout(
            for: result,
            hudSize: CGSize(width: 400, height: 300),
            gap: 20
        )

        XCTAssertTrue(display.localBounds.contains(layout.hudLocalPointRect))
        XCTAssertTrue(display.globalFrame.contains(layout.hudGlobalFrame))
    }

    func testFullSelectionUsesExplicitFallbackPlacement() throws {
        let display = makeDisplay()
        let result = try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: display,
                localStart: .zero,
                localEnd: CGPoint(
                    x: display.pointSize.width,
                    y: display.pointSize.height
                )
            )
        )

        let layout = WaitingForScrollFeedbackGeometry.layout(for: result)

        XCTAssertTrue(layout.usesFallbackPlacement)
        XCTAssertEqual(layout.placementMode, .fallback)
        XCTAssertTrue(display.localBounds.contains(layout.hudLocalPointRect))
    }

    private func makeDisplay() -> DisplaySnapshot {
        DisplaySnapshot(
            displayID: 42,
            globalFrame: CGRect(x: -1440, y: -300, width: 1440, height: 900),
            scale: 2,
            colorSpaceIdentifierOrLabel: "Display P3"
        )
    }

    private func hasAreaIntersection(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        lhs.minX < rhs.maxX
            && lhs.maxX > rhs.minX
            && lhs.minY < rhs.maxY
            && lhs.maxY > rhs.minY
    }
}
