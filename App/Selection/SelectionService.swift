import Foundation
import Observation

enum SelectionSessionState: Equatable, Sendable {
    case idle
    case selecting
    case selectionReadyWaitingForScroll(ScreenSelectionResult)
}

@MainActor
@Observable
final class SelectionService {
    private(set) var state: SelectionSessionState = .idle
    private(set) var tooSmallCount = 0
    private(set) var lastTooSmallMessage: String?
    private(set) var lastPresentationErrorMessage: String?

    private let presenter: SelectionOverlayPresenting
    private let waitingPresenter: WaitingForScrollPresenting?
    private let isUITestLaunch: Bool

    init(
        presenter: SelectionOverlayPresenting,
        waitingPresenter: WaitingForScrollPresenting? = nil,
        isUITestLaunch: Bool = false
    ) {
        self.presenter = presenter
        self.waitingPresenter = waitingPresenter
        self.isUITestLaunch = isUITestLaunch
    }

    var selectionResult: ScreenSelectionResult? {
        guard case let .selectionReadyWaitingForScroll(result) = state else {
            return nil
        }
        return result
    }

    @discardableResult
    func beginSelection() -> Bool {
        guard case .idle = state else {
            // A second hotkey during an active session is intentionally
            // rejected; it must never create a second panel set.
            return false
        }

        tooSmallCount = 0
        lastTooSmallMessage = nil
        lastPresentationErrorMessage = nil
        state = .selecting

        let didBegin = presenter.begin { [weak self] event in
            self?.receive(event)
        }
        if !didBegin {
            state = .idle
            lastPresentationErrorMessage = presenter.lastFailureMessage
                ?? "The selection overlay could not be presented."
        }
        return didBegin
    }

    func handleHotKeyTriggered() {
        switch state {
        case .idle:
            _ = beginSelection()
        case .selecting, .selectionReadyWaitingForScroll:
            cancelSelection()
        }
    }

    func cancelSelection() {
        switch state {
        case .idle:
            return
        case .selecting:
            presenter.cancel()
            if case .selecting = state {
                state = .idle
            }
        case .selectionReadyWaitingForScroll:
            waitingPresenter?.cancel()
            if case .selectionReadyWaitingForScroll = state {
                state = .idle
            }
        }
    }

    func stop() {
        switch state {
        case .idle:
            break
        case .selecting:
            presenter.cancel()
        case .selectionReadyWaitingForScroll:
            waitingPresenter?.cancel()
        }
        state = .idle
        lastTooSmallMessage = nil
        lastPresentationErrorMessage = nil
    }

    /// A UI-test-only bridge for a deterministic result assertion. Normal
    /// launches cannot reach this method because the view hook is absent and
    /// the launch guard remains false.
    func completeSelectionForTesting() {
        guard isUITestLaunch,
              case .selecting = state,
              let testController = presenter as? SelectionOverlayTestControlling else {
            return
        }
        testController.completeSelectionForTesting()
    }

    private func receive(_ event: SelectionOverlayEvent) {
        guard case .selecting = state else {
            // Late callbacks from a closed panel set are harmless.
            return
        }

        switch event {
        case let .completed(result):
            state = .selectionReadyWaitingForScroll(result)
            lastTooSmallMessage = nil
            lastPresentationErrorMessage = nil
            beginWaitingForScroll(with: result)
        case .cancelled:
            state = .idle
            lastTooSmallMessage = nil
            if let failureMessage = presenter.lastFailureMessage {
                lastPresentationErrorMessage = failureMessage
            }
        case .tooSmall:
            tooSmallCount += 1
            lastTooSmallMessage = "The selection is too small. Drag a larger area on one display."
        }
    }

    private func beginWaitingForScroll(with result: ScreenSelectionResult) {
        guard let waitingPresenter else { return }

        let didBegin = waitingPresenter.begin(for: result) { [weak self] event in
            self?.receiveWaitingEvent(event)
        }
        guard !didBegin else { return }

        state = .idle
        lastPresentationErrorMessage = waitingPresenter.lastFailureMessage
            ?? "The waiting-for-scroll feedback could not be presented."
    }

    private func receiveWaitingEvent(_ event: WaitingForScrollEvent) {
        guard case .selectionReadyWaitingForScroll = state else {
            // Late feedback callbacks cannot revive a cancelled session.
            return
        }

        switch event {
        case .cancelled:
            state = .idle
            if let failureMessage = waitingPresenter?.lastFailureMessage {
                lastPresentationErrorMessage = failureMessage
            }
        }
    }
}
