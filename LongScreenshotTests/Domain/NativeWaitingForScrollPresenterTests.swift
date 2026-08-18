import AppKit
import XCTest
@testable import LongScreenshot

@MainActor
final class NativeWaitingForScrollPresenterTests: XCTestCase {
    func testBeginExposesOwnedWindowAndCancelClosesBeforeCallback() throws {
        let factory = FakeWaitingForScrollPanelFactory()
        let presenter = NativeWaitingForScrollPresenter(panelFactory: factory)
        var receivedEvents: [WaitingForScrollEvent] = []
        var closedAtCallback = false
        let result = try makeResult()

        XCTAssertTrue(presenter.begin(for: result) { event in
            receivedEvents.append(event)
            closedAtCallback = factory.panels.allSatisfy(\.isClosed)
        })
        XCTAssertEqual(presenter.captureExclusionWindowDescriptors.count, 1)
        XCTAssertTrue(presenter.captureExclusionWindowDescriptors[0].role.contains("waiting"))

        presenter.cancel()
        presenter.cancel()

        XCTAssertFalse(presenter.isPresenting)
        XCTAssertEqual(receivedEvents, [.cancelled])
        XCTAssertTrue(closedAtCallback)
        XCTAssertTrue(factory.panels.allSatisfy(\.isClosed))
    }

    func testFactoryFailureReturnsFalseWithVisibleError() throws {
        let factory = FakeWaitingForScrollPanelFactory(makePanelResult: false)
        let presenter = NativeWaitingForScrollPresenter(panelFactory: factory)

        XCTAssertFalse(presenter.begin(for: try makeResult()) { _ in })
        XCTAssertFalse(presenter.isPresenting)
        XCTAssertEqual(
            presenter.lastFailureMessage,
            "The waiting-for-scroll feedback could not be presented."
        )
        XCTAssertTrue(presenter.captureExclusionWindowDescriptors.isEmpty)
    }

    func testScreenParameterChangeCancelsClosesAndRemovesObserver() async throws {
        let notificationCenter = NotificationCenter()
        let factory = FakeWaitingForScrollPanelFactory()
        let presenter = NativeWaitingForScrollPresenter(
            panelFactory: factory,
            notificationCenter: notificationCenter
        )
        var receivedEvents: [WaitingForScrollEvent] = []

        XCTAssertTrue(presenter.begin(for: try makeResult()) { event in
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
            "Display configuration changed while waiting for scroll."
        )

        notificationCenter.post(
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        await Task.yield()
        XCTAssertEqual(receivedEvents, [.cancelled])
    }

    func testQueuedScreenChangeFromOldSessionCannotCancelNewSession() async throws {
        let notificationCenter = NotificationCenter()
        let factory = FakeWaitingForScrollPanelFactory()
        let presenter = NativeWaitingForScrollPresenter(
            panelFactory: factory,
            notificationCenter: notificationCenter
        )
        let result = try makeResult()

        XCTAssertTrue(presenter.begin(for: result) { _ in })
        notificationCenter.post(
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        presenter.cancel()
        XCTAssertTrue(presenter.begin(for: result) { _ in })

        await Task.yield()

        XCTAssertTrue(presenter.isPresenting)
        presenter.cancel()
    }

    private func makeResult() throws -> ScreenSelectionResult {
        let display = DisplaySnapshot(
            displayID: 42,
            globalFrame: CGRect(x: -100, y: -200, width: 1000, height: 800),
            scale: 2,
            colorSpaceIdentifierOrLabel: "sRGB"
        )
        return try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: display,
                localStart: CGPoint(x: 40, y: 40),
                localEnd: CGPoint(x: 240, y: 240)
            )
        )
    }
}

@MainActor
private final class FakeWaitingForScrollPanelFactory: WaitingForScrollPanelFactory {
    let makePanelResult: Bool
    private(set) var panels: [FakeWaitingForScrollPanel] = []

    init(makePanelResult: Bool = true) {
        self.makePanelResult = makePanelResult
    }

    func makePanel(
        for result: ScreenSelectionResult,
        layout: WaitingForScrollFeedbackLayout
    ) -> WaitingForScrollPanelControlling? {
        _ = layout
        guard makePanelResult else { return nil }
        let panel = FakeWaitingForScrollPanel(
            descriptor: CaptureExclusionWindowDescriptor(
                role: "waiting-for-scroll-feedback-test",
                windowNumber: 7,
                displayID: result.displayID
            )
        )
        panels.append(panel)
        return panel
    }
}

@MainActor
private final class FakeWaitingForScrollPanel: WaitingForScrollPanelControlling {
    let captureExclusionWindowDescriptor: CaptureExclusionWindowDescriptor?
    private(set) var isClosed = false

    init(descriptor: CaptureExclusionWindowDescriptor) {
        self.captureExclusionWindowDescriptor = descriptor
    }

    func show() {}

    func close() {
        isClosed = true
    }
}
