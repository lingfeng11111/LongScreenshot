import Foundation

enum ScreenRecordingAuthorizationState: Equatable, Sendable {
    case notRequested
    case denied
    case authorized
    case restartRequired
}

/// Platform implementations expose only the two Core Graphics decisions the
/// App layer needs. The domain never receives Core Graphics types or errors.
@MainActor
protocol ScreenRecordingAuthorizationClient: AnyObject {
    func preflightAccess() -> Bool
    func requestAccess() -> Bool
}

/// Persists only whether this app has ever asked macOS for screen recording
/// access. It is not an authorization store and never replaces TCC state.
@MainActor
protocol ScreenRecordingAuthorizationRequestHistoryStoring: AnyObject {
    var hasRequestedAccess: Bool { get }

    func markRequestStarted()
}
