import Foundation

/// A deterministic presenter selected only by the --ui-testing-selection-result
/// launch argument. It provides the UI test hook without registering native
/// windows, hotkeys, login items, or writing a capture file.
@MainActor
final class UITestSelectionOverlayPresenter: SelectionOverlayPresenting,
    SelectionOverlayTestControlling {
    private var eventHandler: SelectionOverlayEventHandler?
    private var display: DisplaySnapshot?

    private(set) var isPresenting = false
    private(set) var lastFailureMessage: String?

    @discardableResult
    func begin(onEvent: @escaping SelectionOverlayEventHandler) -> Bool {
        guard !isPresenting else { return false }
        eventHandler = onEvent
        display = DisplaySnapshot(
            displayID: 1,
            globalFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            scale: 2,
            colorSpaceIdentifierOrLabel: "UI test"
        )
        isPresenting = true
        return true
    }

    func cancel() {
        guard isPresenting else { return }
        finish(with: .cancelled)
    }

    func completeSelectionForTesting() {
        guard isPresenting,
              let display,
              let result = ScreenSelectionGeometry.selection(
                  for: display,
                  localStart: CGPoint(x: 24, y: 24),
                  localEnd: CGPoint(x: 224, y: 224)
              ) else {
            return
        }
        finish(with: .completed(result))
    }

    private func finish(with event: SelectionOverlayEvent) {
        guard isPresenting else { return }
        let handler = eventHandler
        eventHandler = nil
        display = nil
        isPresenting = false
        handler?(event)
    }
}
