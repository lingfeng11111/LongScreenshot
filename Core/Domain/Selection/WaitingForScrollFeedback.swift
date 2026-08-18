import Foundation

enum WaitingForScrollFeedbackPlacementMode: Equatable, Sendable {
    case outsideSelection
    case fallback
}

/// Pure display-local geometry for the temporary waiting-for-scroll feedback.
/// It deliberately contains no window, capture, or platform identity.
struct WaitingForScrollFeedbackLayout: Equatable, Sendable {
    let display: DisplaySnapshot
    let selectionLocalPointRect: CGRect
    let hudLocalPointRect: CGRect
    let placementMode: WaitingForScrollFeedbackPlacementMode

    var usesFallbackPlacement: Bool {
        placementMode == .fallback
    }

    var selectionGlobalFrame: CGRect {
        globalRect(for: selectionLocalPointRect)
    }

    var hudGlobalFrame: CGRect {
        globalRect(for: hudLocalPointRect)
    }

    private func globalRect(for localRect: CGRect) -> CGRect {
        CGRect(
            x: display.globalFrame.minX + localRect.minX,
            y: display.globalFrame.minY + localRect.minY,
            width: localRect.width,
            height: localRect.height
        )
    }
}

enum WaitingForScrollFeedbackGeometry {
    static let defaultHUDSize = CGSize(width: 224, height: 44)
    static let defaultGap: Double = 12

    static func layout(
        for result: ScreenSelectionResult,
        hudSize: CGSize = defaultHUDSize,
        gap: Double = defaultGap
    ) -> WaitingForScrollFeedbackLayout {
        let display = result.display
        let bounds = display.localBounds
        let selection = standardizedAndClamped(
            result.localPointRect,
            within: bounds
        )
        let resolvedHUDSize = CGSize(
            width: min(max(0, hudSize.width), max(0, bounds.width)),
            height: min(max(0, hudSize.height), max(0, bounds.height))
        )
        let positiveGap = max(0, gap)

        let candidates = [
            CGRect(
                x: selection.midX - resolvedHUDSize.width / 2,
                y: selection.maxY + positiveGap,
                width: resolvedHUDSize.width,
                height: resolvedHUDSize.height
            ),
            CGRect(
                x: selection.midX - resolvedHUDSize.width / 2,
                y: selection.minY - positiveGap - resolvedHUDSize.height,
                width: resolvedHUDSize.width,
                height: resolvedHUDSize.height
            ),
            CGRect(
                x: selection.maxX + positiveGap,
                y: selection.midY - resolvedHUDSize.height / 2,
                width: resolvedHUDSize.width,
                height: resolvedHUDSize.height
            ),
            CGRect(
                x: selection.minX - positiveGap - resolvedHUDSize.width,
                y: selection.midY - resolvedHUDSize.height / 2,
                width: resolvedHUDSize.width,
                height: resolvedHUDSize.height
            )
        ]

        if let outsideCandidate = candidates
            .map({ clamped($0, within: bounds) })
            .first(where: { !hasAreaIntersection($0, selection) }) {
            return WaitingForScrollFeedbackLayout(
                display: display,
                selectionLocalPointRect: selection,
                hudLocalPointRect: outsideCandidate,
                placementMode: .outsideSelection
            )
        }

        let fallback = clamped(
            CGRect(
                x: bounds.midX - resolvedHUDSize.width / 2,
                y: bounds.midY - resolvedHUDSize.height / 2,
                width: resolvedHUDSize.width,
                height: resolvedHUDSize.height
            ),
            within: bounds
        )
        return WaitingForScrollFeedbackLayout(
            display: display,
            selectionLocalPointRect: selection,
            hudLocalPointRect: fallback,
            placementMode: .fallback
        )
    }

    private static func standardizedAndClamped(
        _ rect: CGRect,
        within bounds: CGRect
    ) -> CGRect {
        clamped(rect.standardized, within: bounds)
    }

    private static func clamped(
        _ rect: CGRect,
        within bounds: CGRect
    ) -> CGRect {
        let width = min(max(0, rect.width), max(0, bounds.width))
        let height = min(max(0, rect.height), max(0, bounds.height))
        let maximumX = bounds.maxX - width
        let maximumY = bounds.maxY - height

        return CGRect(
            x: min(max(rect.minX, bounds.minX), maximumX),
            y: min(max(rect.minY, bounds.minY), maximumY),
            width: width,
            height: height
        )
    }

    private static func hasAreaIntersection(
        _ lhs: CGRect,
        _ rhs: CGRect
    ) -> Bool {
        lhs.minX < rhs.maxX
            && lhs.maxX > rhs.minX
            && lhs.minY < rhs.maxY
            && lhs.maxY > rhs.minY
    }
}
