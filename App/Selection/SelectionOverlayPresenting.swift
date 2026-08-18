typealias SelectionOverlayEventHandler = @MainActor (SelectionOverlayEvent) -> Void

@MainActor
protocol SelectionOverlayPresenting: AnyObject {
    var isPresenting: Bool { get }
    var lastFailureMessage: String? { get }

    @discardableResult
    func begin(onEvent: @escaping SelectionOverlayEventHandler) -> Bool

    func cancel()
}

/// Kept separate from the production presenter API. It is only reachable
/// from the --ui-testing launch hook and never from a normal user action.
@MainActor
protocol SelectionOverlayTestControlling: AnyObject {
    func completeSelectionForTesting()
}

enum WaitingForScrollEvent: Equatable, Sendable {
    case cancelled
}

typealias WaitingForScrollEventHandler = @MainActor (WaitingForScrollEvent) -> Void

@MainActor
protocol WaitingForScrollPresenting: AnyObject {
    var isPresenting: Bool { get }
    var lastFailureMessage: String? { get }

    @discardableResult
    func begin(
        for result: ScreenSelectionResult,
        onEvent: @escaping WaitingForScrollEventHandler
    ) -> Bool

    func cancel()
}
