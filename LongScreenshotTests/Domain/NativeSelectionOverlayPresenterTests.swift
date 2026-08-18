import XCTest
@testable import LongScreenshot

@MainActor
final class NativeSelectionOverlayPresenterTests: XCTestCase {
    func testBeginCreatesOnePanelPerDisplayAndRepeatedBeginIsRejected() {
        let displays = [
            makeDisplay(id: 1, frame: CGRect(x: -1000, y: 0, width: 1000, height: 800)),
            makeDisplay(id: 2, frame: CGRect(x: 0, y: -900, width: 1440, height: 900))
        ]
        let provider = FakeDisplaySnapshotProvider(snapshots: displays)
        let factory = FakeSelectionOverlayPanelFactory()
        let presenter = NativeSelectionOverlayPresenter(
            screenProvider: provider,
            panelFactory: factory
        )

        XCTAssertTrue(presenter.begin { _ in })
        XCTAssertFalse(presenter.begin { _ in })
        XCTAssertTrue(presenter.isPresenting)
        XCTAssertEqual(factory.panels.count, 2)
        XCTAssertTrue(factory.panels.allSatisfy(\.isShown))
        presenter.cancel()
    }

    func testCancelClosesEveryPanelBeforeCallbackAndIsIdempotent() {
        let factory = FakeSelectionOverlayPanelFactory()
        let presenter = NativeSelectionOverlayPresenter(
            screenProvider: FakeDisplaySnapshotProvider(snapshots: [makeDisplay(id: 1)]),
            panelFactory: factory
        )
        var receivedEvents: [SelectionOverlayEvent] = []
        var allClosedAtCallback = false

        XCTAssertTrue(presenter.begin { event in
            receivedEvents.append(event)
            allClosedAtCallback = factory.panels.allSatisfy(\.isClosed)
        })
        presenter.cancel()
        presenter.cancel()

        XCTAssertFalse(presenter.isPresenting)
        XCTAssertEqual(receivedEvents, [.cancelled])
        XCTAssertTrue(allClosedAtCallback)
        XCTAssertTrue(factory.panels.allSatisfy(\.isClosed))
    }

    func testCompletionClosesAllPanelsAndLateEventsAreIgnored() throws {
        let factory = FakeSelectionOverlayPanelFactory()
        let presenter = NativeSelectionOverlayPresenter(
            screenProvider: FakeDisplaySnapshotProvider(
                snapshots: [makeDisplay(id: 1), makeDisplay(id: 2)]
            ),
            panelFactory: factory
        )
        var receivedEvents: [SelectionOverlayEvent] = []
        var allClosedAtCallback = false

        XCTAssertTrue(presenter.begin { event in
            receivedEvents.append(event)
            allClosedAtCallback = factory.panels.allSatisfy(\.isClosed)
        })
        let result = try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: makeDisplay(id: 1),
                localStart: CGPoint(x: 20, y: 20),
                localEnd: CGPoint(x: 100, y: 100)
            )
        )

        factory.panels[0].emit(.completed(result))
        factory.panels[1].emit(.cancelled)

        XCTAssertEqual(receivedEvents, [.completed(result)])
        XCTAssertTrue(allClosedAtCallback)
        XCTAssertFalse(presenter.isPresenting)
    }

    func testProviderFailureIsVisibleAndCreatesNoPanels() {
        let provider = FakeDisplaySnapshotProvider(
            error: NSScreenSnapshotProviderError.missingDisplayID(index: 1)
        )
        let factory = FakeSelectionOverlayPanelFactory()
        let presenter = NativeSelectionOverlayPresenter(
            screenProvider: provider,
            panelFactory: factory
        )

        XCTAssertFalse(presenter.begin { _ in })
        XCTAssertFalse(presenter.isPresenting)
        XCTAssertTrue(presenter.lastFailureMessage?.contains("screen 1") == true)
        XCTAssertTrue(factory.panels.isEmpty)
    }

    func testScreenParameterChangeCancelsAndRemovesObserver() async {
        let notificationCenter = NotificationCenter()
        let factory = FakeSelectionOverlayPanelFactory()
        let presenter = NativeSelectionOverlayPresenter(
            screenProvider: FakeDisplaySnapshotProvider(
                snapshots: [makeDisplay(id: 1)]
            ),
            panelFactory: factory,
            notificationCenter: notificationCenter
        )
        var receivedEvents: [SelectionOverlayEvent] = []

        XCTAssertTrue(presenter.begin { event in
            receivedEvents.append(event)
        })

        notificationCenter.post(
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        await Task.yield()

        XCTAssertFalse(presenter.isPresenting)
        XCTAssertEqual(receivedEvents, [.cancelled])
        XCTAssertTrue(factory.panels.allSatisfy(\.isClosed))
        XCTAssertEqual(
            presenter.lastFailureMessage,
            "Display configuration changed during selection."
        )

        notificationCenter.post(
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        await Task.yield()
        XCTAssertEqual(receivedEvents, [.cancelled])
    }

    func testQueuedScreenChangeFromOldSessionCannotCancelNewSession() async {
        let notificationCenter = NotificationCenter()
        let factory = FakeSelectionOverlayPanelFactory()
        let presenter = NativeSelectionOverlayPresenter(
            screenProvider: FakeDisplaySnapshotProvider(
                snapshots: [makeDisplay(id: 42)]
            ),
            panelFactory: factory,
            notificationCenter: notificationCenter
        )

        XCTAssertTrue(presenter.begin { _ in })
        notificationCenter.post(
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        presenter.cancel()
        XCTAssertTrue(presenter.begin { _ in })

        await Task.yield()

        XCTAssertTrue(presenter.isPresenting)
        presenter.cancel()
    }

    private func makeDisplay(
        id: UInt32,
        frame: CGRect = CGRect(x: 0, y: 0, width: 800, height: 600)
    ) -> DisplaySnapshot {
        DisplaySnapshot(
            displayID: id,
            globalFrame: frame,
            scale: 2,
            colorSpaceIdentifierOrLabel: "sRGB"
        )
    }
}

@MainActor
private final class FakeDisplaySnapshotProvider: DisplaySnapshotProviding {
    private let storedSnapshots: [DisplaySnapshot]
    private let storedError: Error?

    init(
        snapshots: [DisplaySnapshot] = [],
        error: Error? = nil
    ) {
        self.storedSnapshots = snapshots
        self.storedError = error
    }

    func snapshots() throws -> [DisplaySnapshot] {
        if let storedError {
            throw storedError
        }
        return storedSnapshots
    }
}

@MainActor
private final class FakeSelectionOverlayPanelFactory: SelectionOverlayPanelFactory {
    private(set) var panels: [FakeSelectionOverlayPanel] = []

    func makePanel(
        for display: DisplaySnapshot,
        onEvent: @escaping SelectionOverlayEventHandler
    ) -> SelectionOverlayPanelControlling {
        let panel = FakeSelectionOverlayPanel(
            display: display,
            onEvent: onEvent
        )
        panels.append(panel)
        return panel
    }
}

@MainActor
private final class FakeSelectionOverlayPanel: SelectionOverlayPanelControlling {
    let display: DisplaySnapshot
    private let onEvent: SelectionOverlayEventHandler
    private(set) var isShown = false
    private(set) var isClosed = false

    init(
        display: DisplaySnapshot,
        onEvent: @escaping SelectionOverlayEventHandler
    ) {
        self.display = display
        self.onEvent = onEvent
    }

    func show() {
        isShown = true
    }

    func close() {
        isClosed = true
    }

    func emit(_ event: SelectionOverlayEvent) {
        onEvent(event)
    }
}
