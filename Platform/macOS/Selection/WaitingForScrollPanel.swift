import AppKit

@MainActor
protocol WaitingForScrollPanelControlling: AnyObject {
    var captureExclusionWindowDescriptor: CaptureExclusionWindowDescriptor? { get }

    func show()
    func close()
}

@MainActor
protocol WaitingForScrollPanelFactory: AnyObject {
    func makePanel(
        for result: ScreenSelectionResult,
        layout: WaitingForScrollFeedbackLayout
    ) -> WaitingForScrollPanelControlling?
}

@MainActor
final class NativeWaitingForScrollPanelFactory: WaitingForScrollPanelFactory {
    func makePanel(
        for result: ScreenSelectionResult,
        layout: WaitingForScrollFeedbackLayout
    ) -> WaitingForScrollPanelControlling? {
        WaitingForScrollPanel(
            result: result,
            layout: layout
        )
    }
}

@MainActor
final class WaitingForScrollPanel: NSPanel, WaitingForScrollPanelControlling {
    private let displayID: UInt32
    private let feedbackView: WaitingForScrollView
    private var didClose = false

    init(
        result: ScreenSelectionResult,
        layout: WaitingForScrollFeedbackLayout
    ) {
        self.displayID = result.displayID
        self.feedbackView = WaitingForScrollView(
            display: result.display,
            layout: layout
        )

        super.init(
            contentRect: result.display.globalFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = .floating
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        ignoresMouseEvents = true
        acceptsMouseMovedEvents = false
        becomesKeyOnlyIfNeeded = false
        contentView = feedbackView

        feedbackView.setAccessibilityElement(true)
        feedbackView.setAccessibilityRole(.group)
        feedbackView.setAccessibilityLabel(
            "Waiting for scroll feedback for display \(displayID)"
        )
        feedbackView.setAccessibilityIdentifier(
            "waiting-for-scroll-display-\(displayID)"
        )

        assert(
            feedbackView.bounds.size == result.display.pointSize,
            "Waiting feedback bounds must match the display point size."
        )
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    var captureExclusionWindowDescriptor: CaptureExclusionWindowDescriptor? {
        guard windowNumber > 0 else { return nil }
        return CaptureExclusionWindowDescriptor(
            role: "waiting-for-scroll-feedback",
            windowNumber: windowNumber,
            displayID: displayID
        )
    }

    func show() {
        assert(
            contentView?.bounds.size == feedbackView.bounds.size,
            "Waiting feedback bounds must match the display point size."
        )
        orderFrontRegardless()
    }

    override func close() {
        guard !didClose else { return }
        didClose = true
        orderOut(nil)
        super.close()
    }
}

@MainActor
final class WaitingForScrollView: NSView {
    private let display: DisplaySnapshot
    private let layout: WaitingForScrollFeedbackLayout

    init(
        display: DisplaySnapshot,
        layout: WaitingForScrollFeedbackLayout
    ) {
        self.display = display
        self.layout = layout
        super.init(frame: CGRect(origin: .zero, size: display.pointSize))
    }

    required init?(coder: NSCoder) {
        fatalError("Waiting feedback is created programmatically.")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        NSColor.systemBlue.withAlphaComponent(0.9).setStroke()
        let selectionPath = NSBezierPath(
            rect: layout.selectionLocalPointRect.insetBy(dx: 1, dy: 1)
        )
        selectionPath.lineWidth = 2
        selectionPath.stroke()

        let hudRect = layout.hudLocalPointRect
        guard !hudRect.isEmpty else { return }

        NSColor.windowBackgroundColor.withAlphaComponent(0.92).setFill()
        NSBezierPath(roundedRect: hudRect, xRadius: 8, yRadius: 8).fill()

        NSColor.separatorColor.setStroke()
        let borderPath = NSBezierPath(
            roundedRect: hudRect.insetBy(dx: 0.5, dy: 0.5),
            xRadius: 8,
            yRadius: 8
        )
        borderPath.lineWidth = 1
        borderPath.stroke()

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: NSColor.labelColor
        ]
        let message = "Scroll to start · Shortcut cancels"
        let messageRect = hudRect.insetBy(dx: 12, dy: 12)
        (message as NSString).draw(
            in: messageRect,
            withAttributes: attributes
        )
    }
}
