import Foundation

/// Deterministic waiting feedback used only with --ui-testing-selection-result.
/// It never observes scrolling and never creates a native window or file.
@MainActor
final class UITestWaitingForScrollPresenter: WaitingForScrollPresenting {
    private var eventHandler: WaitingForScrollEventHandler?

    private(set) var isPresenting = false
    private(set) var lastFailureMessage: String?

    @discardableResult
    func begin(
        for result: ScreenSelectionResult,
        onEvent: @escaping WaitingForScrollEventHandler
    ) -> Bool {
        guard !isPresenting else { return false }
        _ = result
        lastFailureMessage = nil
        eventHandler = onEvent
        isPresenting = true
        return true
    }

    func cancel() {
        guard isPresenting else { return }
        let handler = eventHandler
        eventHandler = nil
        isPresenting = false
        handler?(.cancelled)
    }
}
