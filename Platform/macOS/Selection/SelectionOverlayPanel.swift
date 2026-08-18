import AppKit

@MainActor
protocol SelectionOverlayPanelControlling: AnyObject {
    func show()
    func close()
}

@MainActor
protocol SelectionOverlayPanelFactory: AnyObject {
    func makePanel(
        for display: DisplaySnapshot,
        onEvent: @escaping SelectionOverlayEventHandler
    ) -> SelectionOverlayPanelControlling
}

@MainActor
final class NativeSelectionOverlayPanelFactory: SelectionOverlayPanelFactory {
    func makePanel(
        for display: DisplaySnapshot,
        onEvent: @escaping SelectionOverlayEventHandler
    ) -> SelectionOverlayPanelControlling {
        SelectionOverlayPanel(display: display, onEvent: onEvent)
    }
}

@MainActor
final class SelectionOverlayPanel: NSPanel, SelectionOverlayPanelControlling {
    private let display: DisplaySnapshot
    private let selectionView: SelectionOverlayView
    private var didClose = false

    init(
        display: DisplaySnapshot,
        onEvent: @escaping SelectionOverlayEventHandler
    ) {
        self.display = display
        self.selectionView = SelectionOverlayView(
            display: display,
            onEvent: onEvent
        )

        super.init(
            contentRect: display.globalFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = .screenSaver
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        becomesKeyOnlyIfNeeded = false
        contentView = selectionView

        selectionView.setAccessibilityElement(true)
        selectionView.setAccessibilityRole(.group)
        selectionView.setAccessibilityLabel(
            "Selection overlay for display \(display.displayID)"
        )
        selectionView.setAccessibilityIdentifier(
            "selection-overlay-display-\(display.displayID)"
        )

        assert(
            selectionView.bounds.size == display.pointSize,
            "Selection overlay bounds must match the screen point size."
        )
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func show() {
        assert(
            contentView?.bounds.size == display.pointSize,
            "Selection overlay bounds must match the screen point size."
        )
        orderFrontRegardless()
        makeKeyAndOrderFront(nil)
        makeFirstResponder(selectionView)
    }

    override func close() {
        guard !didClose else { return }
        didClose = true
        orderOut(nil)
        super.close()
    }
}

@MainActor
final class SelectionOverlayView: NSView {
    private let display: DisplaySnapshot
    private let onEvent: SelectionOverlayEventHandler

    private var dragStart: CGPoint?
    private var dragCurrent: CGPoint?
    private var showsTooSmallFeedback = false

    init(
        display: DisplaySnapshot,
        onEvent: @escaping SelectionOverlayEventHandler
    ) {
        self.display = display
        self.onEvent = onEvent
        super.init(frame: CGRect(origin: .zero, size: display.pointSize))
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("Selection overlays are created programmatically.")
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        assert(
            bounds.size == display.pointSize,
            "Selection overlay view bounds must match the screen point size."
        )
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        NSColor.black.withAlphaComponent(0.28).setFill()
        bounds.fill()

        if let selectionRect {
            NSColor.white.withAlphaComponent(0.16).setFill()
            selectionRect.fill()
            NSColor.white.setStroke()
            let border = NSBezierPath(rect: selectionRect)
            border.lineWidth = 2
            border.stroke()
        }

        let message: String
        if showsTooSmallFeedback {
            message = "Drag a larger area on this display · Esc to cancel"
        } else if dragStart == nil {
            message = "Drag to select one display · Esc to cancel"
        } else {
            message = "Release to select · Esc to cancel"
        }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .medium),
            .foregroundColor: NSColor.white
        ]
        let messageRect = NSRect(
            x: 24,
            y: max(24, bounds.maxY - 52),
            width: max(200, bounds.width - 48),
            height: 24
        )
        (message as NSString).draw(in: messageRect, withAttributes: attributes)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        dragStart = localPoint(for: event)
        dragCurrent = dragStart
        showsTooSmallFeedback = false
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard dragStart != nil else { return }
        dragCurrent = localPoint(for: event)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let dragStart else { return }
        let dragEnd = localPoint(for: event)
        dragCurrent = dragEnd

        if let result = ScreenSelectionGeometry.selection(
            for: display,
            localStart: dragStart,
            localEnd: dragEnd
        ) {
            resetDrag()
            onEvent(.completed(result))
        } else {
            resetDrag()
            showsTooSmallFeedback = true
            onEvent(.tooSmall)
            needsDisplay = true
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            resetDrag()
            onEvent(.cancelled)
            return
        }
        super.keyDown(with: event)
    }

    private var selectionRect: CGRect? {
        guard let dragStart, let dragCurrent else { return nil }
        return ScreenSelectionGeometry.normalizedAndClampedPointRect(
            start: dragStart,
            end: dragCurrent,
            within: display
        )
    }

    private func resetDrag() {
        dragStart = nil
        dragCurrent = nil
    }

    private func localPoint(for event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }
}
