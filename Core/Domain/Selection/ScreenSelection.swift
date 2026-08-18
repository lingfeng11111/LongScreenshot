import Foundation

/// A frozen, AppKit-free description of one display in global screen space.
struct DisplaySnapshot: Equatable, Sendable {
    let displayID: UInt32
    let globalFrame: CGRect
    let pointSize: CGSize
    let scale: Double
    let colorSpaceIdentifierOrLabel: String

    init(
        displayID: UInt32,
        globalFrame: CGRect,
        scale: Double,
        pointSize: CGSize? = nil,
        colorSpaceIdentifierOrLabel: String
    ) {
        let resolvedPointSize = pointSize ?? globalFrame.size
        precondition(scale > 0, "A display scale must be positive.")
        precondition(
            resolvedPointSize == globalFrame.size,
            "A display snapshot point size must match its global frame size."
        )

        self.displayID = displayID
        self.globalFrame = globalFrame
        self.pointSize = resolvedPointSize
        self.scale = scale
        self.colorSpaceIdentifierOrLabel = colorSpaceIdentifierOrLabel
    }

    var localBounds: CGRect {
        CGRect(origin: .zero, size: pointSize)
    }

    func containsGlobalPoint(_ point: CGPoint) -> Bool {
        point.x >= globalFrame.minX
            && point.x <= globalFrame.maxX
            && point.y >= globalFrame.minY
            && point.y <= globalFrame.maxY
    }
}

struct DisplayLocalPixelRect: Equatable, Sendable {
    let x: Int
    let y: Int
    let width: Int
    let height: Int

    var maxX: Int { x + width }
    var maxY: Int { y + height }
}

struct ScreenSelectionResult: Equatable, Sendable {
    let display: DisplaySnapshot
    let localPointRect: CGRect
    let displayLocalPixelRect: DisplayLocalPixelRect

    var displayID: UInt32 { display.displayID }
    var globalFrame: CGRect { display.globalFrame }
    var pointSize: CGSize { display.pointSize }
    var scale: Double { display.scale }
    var colorSpaceIdentifierOrLabel: String {
        display.colorSpaceIdentifierOrLabel
    }
}

enum SelectionOverlayEvent: Equatable, Sendable {
    case completed(ScreenSelectionResult)
    case cancelled
    case tooSmall
}

enum ScreenSelectionGeometry {
    /// Twelve points keeps an accidental click or tiny drag from becoming a
    /// screenshot region while remaining practical on 1x and Retina screens.
    static let defaultMinimumSideLength: Double = 12

    static func normalizedAndClampedPointRect(
        start: CGPoint,
        end: CGPoint,
        within display: DisplaySnapshot
    ) -> CGRect {
        let start = clampedLocalPoint(start, within: display.localBounds)
        let end = clampedLocalPoint(end, within: display.localBounds)

        return CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(start.x - end.x),
            height: abs(start.y - end.y)
        )
    }

    static func selection(
        for display: DisplaySnapshot,
        localStart: CGPoint,
        localEnd: CGPoint,
        minimumSideLength: Double = defaultMinimumSideLength
    ) -> ScreenSelectionResult? {
        let pointRect = normalizedAndClampedPointRect(
            start: localStart,
            end: localEnd,
            within: display
        )
        guard pointRect.width >= minimumSideLength,
              pointRect.height >= minimumSideLength else {
            return nil
        }

        return ScreenSelectionResult(
            display: display,
            localPointRect: pointRect,
            displayLocalPixelRect: displayLocalPixelRect(
                for: pointRect,
                display: display
            )
        )
    }

    /// A global-space convenience used by tests and future adapters. Both
    /// endpoints must belong to this display, so a single result can never
    /// combine two displays.
    static func selection(
        for display: DisplaySnapshot,
        globalStart: CGPoint,
        globalEnd: CGPoint,
        minimumSideLength: Double = defaultMinimumSideLength
    ) -> ScreenSelectionResult? {
        guard display.containsGlobalPoint(globalStart),
              display.containsGlobalPoint(globalEnd) else {
            return nil
        }

        return selection(
            for: display,
            localStart: localPoint(fromGlobal: globalStart, display: display),
            localEnd: localPoint(fromGlobal: globalEnd, display: display),
            minimumSideLength: minimumSideLength
        )
    }

    static func localPoint(
        fromGlobal point: CGPoint,
        display: DisplaySnapshot
    ) -> CGPoint {
        CGPoint(
            x: point.x - display.globalFrame.minX,
            y: point.y - display.globalFrame.minY
        )
    }

    static func displayLocalPixelRect(
        for pointRect: CGRect,
        display: DisplaySnapshot
    ) -> DisplayLocalPixelRect {
        let safePointRect = standardizedAndClampedPointRect(
            pointRect,
            within: display.localBounds
        )
        let scale = display.scale

        // Use edge rounding rather than rounding origin and size separately.
        // This preserves every pixel touched by the point-space selection.
        let xMin = Int((Double(safePointRect.minX) * scale).rounded(.down))
        let xMax = Int((Double(safePointRect.maxX) * scale).rounded(.up))
        let yMin = Int(
            (Double(display.pointSize.height - safePointRect.maxY) * scale)
                .rounded(.down)
        )
        let yMax = Int(
            (Double(display.pointSize.height - safePointRect.minY) * scale)
                .rounded(.up)
        )

        return DisplayLocalPixelRect(
            x: xMin,
            y: yMin,
            width: max(0, xMax - xMin),
            height: max(0, yMax - yMin)
        )
    }

    private static func clampedLocalPoint(
        _ point: CGPoint,
        within bounds: CGRect
    ) -> CGPoint {
        CGPoint(
            x: min(max(point.x, bounds.minX), bounds.maxX),
            y: min(max(point.y, bounds.minY), bounds.maxY)
        )
    }

    private static func standardizedAndClampedPointRect(
        _ pointRect: CGRect,
        within bounds: CGRect
    ) -> CGRect {
        let standardized = pointRect.standardized
        let minPoint = clampedLocalPoint(
            CGPoint(x: standardized.minX, y: standardized.minY),
            within: bounds
        )
        let maxPoint = clampedLocalPoint(
            CGPoint(x: standardized.maxX, y: standardized.maxY),
            within: bounds
        )

        return CGRect(
            x: minPoint.x,
            y: minPoint.y,
            width: max(0, maxPoint.x - minPoint.x),
            height: max(0, maxPoint.y - minPoint.y)
        )
    }
}
