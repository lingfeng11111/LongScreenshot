import XCTest
@testable import LongScreenshot

@MainActor
final class SelectionServiceTests: XCTestCase {
    func testHotKeyBeginsOneSessionAndRepeatedBeginIsRejected() {
        let presenter = FakeSelectionOverlayPresenter()
        let service = SelectionService(presenter: presenter)

        XCTAssertTrue(service.beginSelection())
        XCTAssertFalse(service.beginSelection())
        XCTAssertEqual(presenter.beginCallCount, 1)
        XCTAssertEqual(service.state, .selecting)
    }

    func testTooSmallKeepsSelectingAndPublishesFeedback() {
        let presenter = FakeSelectionOverlayPresenter()
        let service = SelectionService(presenter: presenter)
        _ = service.beginSelection()

        presenter.emit(.tooSmall)

        XCTAssertEqual(service.state, .selecting)
        XCTAssertEqual(service.tooSmallCount, 1)
        XCTAssertTrue(service.lastTooSmallMessage?.contains("larger") == true)
    }

    func testCompletionKeepsFrozenResultAfterPresenterCloses() throws {
        let presenter = FakeSelectionOverlayPresenter()
        let service = SelectionService(presenter: presenter)
        _ = service.beginSelection()
        let result = try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: makeDisplay(),
                localStart: CGPoint(x: 20, y: 20),
                localEnd: CGPoint(x: 120, y: 120)
            )
        )

        presenter.emit(.completed(result))

        XCTAssertFalse(presenter.isPresenting)
        XCTAssertEqual(service.state, .selectionReadyWaitingForScroll(result))
        XCTAssertEqual(service.selectionResult, result)

        // A late cancellation from a closed panel cannot erase the result.
        presenter.emit(.cancelled)
        XCTAssertEqual(service.state, .selectionReadyWaitingForScroll(result))
    }

    func testCancelIsIdempotentAndStopsPresenter() {
        let presenter = FakeSelectionOverlayPresenter()
        let service = SelectionService(presenter: presenter)
        _ = service.beginSelection()

        service.cancelSelection()
        service.cancelSelection()

        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(presenter.cancelCallCount, 1)
        XCTAssertFalse(presenter.isPresenting)
    }

    func testFailedBeginIsVisibleInAppState() {
        let presenter = FakeSelectionOverlayPresenter()
        presenter.beginResult = false
        presenter.lastFailureMessage = "No display metadata was available."
        let service = SelectionService(presenter: presenter)

        XCTAssertFalse(service.beginSelection())
        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(service.lastPresentationErrorMessage, "No display metadata was available.")
    }

    func testCompletionStartsWaitingFeedbackAfterSelectionPresenterFinishes() throws {
        let presenter = FakeSelectionOverlayPresenter()
        let waitingPresenter = FakeWaitingForScrollPresenter(
            isSelectionPresenterPresenting: { presenter.isPresenting }
        )
        let service = SelectionService(
            presenter: presenter,
            waitingPresenter: waitingPresenter
        )
        _ = service.beginSelection()
        let result = try makeResult()

        presenter.emit(.completed(result))

        XCTAssertEqual(service.state, .selectionReadyWaitingForScroll(result))
        XCTAssertEqual(waitingPresenter.beginCallCount, 1)
        XCTAssertTrue(waitingPresenter.isPresenting)
        XCTAssertEqual(waitingPresenter.selectionPresenterWasPresentingAtBegin, false)
    }

    func testWaitingFeedbackFailureReturnsToIdleAndIsVisible() throws {
        let presenter = FakeSelectionOverlayPresenter()
        let waitingPresenter = FakeWaitingForScrollPresenter()
        waitingPresenter.beginResult = false
        waitingPresenter.lastFailureMessage = "Waiting feedback could not be presented."
        let service = SelectionService(
            presenter: presenter,
            waitingPresenter: waitingPresenter
        )
        _ = service.beginSelection()

        presenter.emit(.completed(try makeResult()))

        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(
            service.lastPresentationErrorMessage,
            "Waiting feedback could not be presented."
        )
    }

    func testWaitingCancellationFailureReturnsToIdleWithVisibleError() throws {
        let presenter = FakeSelectionOverlayPresenter()
        let waitingPresenter = FakeWaitingForScrollPresenter()
        waitingPresenter.cancelFailureMessage = "Display configuration changed while waiting for scroll."
        let service = SelectionService(
            presenter: presenter,
            waitingPresenter: waitingPresenter
        )
        _ = service.beginSelection()
        presenter.emit(.completed(try makeResult()))

        service.cancelSelection()

        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(
            service.lastPresentationErrorMessage,
            "Display configuration changed while waiting for scroll."
        )
    }

    func testHotKeyCancelsSelectingAndWaitingWithoutCreatingAnotherSession() throws {
        let presenter = FakeSelectionOverlayPresenter()
        let waitingPresenter = FakeWaitingForScrollPresenter()
        let service = SelectionService(
            presenter: presenter,
            waitingPresenter: waitingPresenter
        )

        service.handleHotKeyTriggered()
        service.handleHotKeyTriggered()
        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(presenter.beginCallCount, 1)
        XCTAssertEqual(presenter.cancelCallCount, 1)

        service.handleHotKeyTriggered()
        presenter.emit(.completed(try makeResult()))
        XCTAssertTrue(waitingPresenter.isPresenting)

        service.handleHotKeyTriggered()
        service.cancelSelection()
        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(waitingPresenter.cancelCallCount, 1)
    }

    func testStopCancelsWaitingAndLateWaitingEventIsIgnored() throws {
        let presenter = FakeSelectionOverlayPresenter()
        let waitingPresenter = FakeWaitingForScrollPresenter()
        let service = SelectionService(
            presenter: presenter,
            waitingPresenter: waitingPresenter
        )
        _ = service.beginSelection()
        let result = try makeResult()
        presenter.emit(.completed(result))

        service.stop()
        waitingPresenter.emit(.cancelled)

        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(waitingPresenter.cancelCallCount, 1)
        XCTAssertNil(service.selectionResult)
    }

    func testDisplayChangeCancellationKeepsPresenterFailureVisible() {
        let presenter = FakeSelectionOverlayPresenter()
        presenter.cancelFailureMessage = "Display configuration changed during selection."
        let service = SelectionService(presenter: presenter)
        _ = service.beginSelection()

        service.cancelSelection()

        XCTAssertEqual(service.state, .idle)
        XCTAssertEqual(
            service.lastPresentationErrorMessage,
            "Display configuration changed during selection."
        )
    }

    private func makeDisplay() -> DisplaySnapshot {
        DisplaySnapshot(
            displayID: 2,
            globalFrame: CGRect(x: 0, y: 0, width: 800, height: 600),
            scale: 1,
            colorSpaceIdentifierOrLabel: "sRGB"
        )
    }

    private func makeResult() throws -> ScreenSelectionResult {
        try XCTUnwrap(
            ScreenSelectionGeometry.selection(
                for: makeDisplay(),
                localStart: CGPoint(x: 20, y: 20),
                localEnd: CGPoint(x: 120, y: 120)
            )
        )
    }
}

@MainActor
private final class FakeSelectionOverlayPresenter: SelectionOverlayPresenting {
    var isPresenting = false
    var lastFailureMessage: String?
    var beginResult = true
    var cancelFailureMessage: String?
    private(set) var beginCallCount = 0
    private(set) var cancelCallCount = 0
    private var handler: SelectionOverlayEventHandler?

    @discardableResult
    func begin(onEvent: @escaping SelectionOverlayEventHandler) -> Bool {
        beginCallCount += 1
        guard beginResult, !isPresenting else { return false }
        handler = onEvent
        isPresenting = true
        return true
    }

    func cancel() {
        guard isPresenting else { return }
        cancelCallCount += 1
        isPresenting = false
        lastFailureMessage = cancelFailureMessage
        handler?(.cancelled)
    }

    func emit(_ event: SelectionOverlayEvent) {
        if case .completed = event {
            isPresenting = false
        } else if case .cancelled = event {
            isPresenting = false
        }
        handler?(event)
    }
}

@MainActor
private final class FakeWaitingForScrollPresenter: WaitingForScrollPresenting {
    var isPresenting = false
    var lastFailureMessage: String?
    var beginResult = true
    var cancelFailureMessage: String?
    private let isSelectionPresenterPresenting: (() -> Bool)?
    private(set) var selectionPresenterWasPresentingAtBegin: Bool?
    private(set) var beginCallCount = 0
    private(set) var cancelCallCount = 0
    private var handler: WaitingForScrollEventHandler?

    init(isSelectionPresenterPresenting: (() -> Bool)? = nil) {
        self.isSelectionPresenterPresenting = isSelectionPresenterPresenting
    }

    @discardableResult
    func begin(
        for result: ScreenSelectionResult,
        onEvent: @escaping WaitingForScrollEventHandler
    ) -> Bool {
        _ = result
        beginCallCount += 1
        selectionPresenterWasPresentingAtBegin = isSelectionPresenterPresenting?()
        guard beginResult, !isPresenting else { return false }
        handler = onEvent
        isPresenting = true
        return true
    }

    func cancel() {
        guard isPresenting else { return }
        cancelCallCount += 1
        let storedHandler = handler
        handler = nil
        isPresenting = false
        lastFailureMessage = cancelFailureMessage
        storedHandler?(.cancelled)
    }

    func emit(_ event: WaitingForScrollEvent) {
        isPresenting = false
        handler?(event)
    }
}
