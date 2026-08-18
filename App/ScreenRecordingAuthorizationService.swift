import Foundation
import Observation

@MainActor
@Observable
final class ScreenRecordingAuthorizationService {
    private let client: ScreenRecordingAuthorizationClient
    private let requestHistory: ScreenRecordingAuthorizationRequestHistoryStoring
    private let launchHadAccess: Bool

    private(set) var state: ScreenRecordingAuthorizationState

    init(
        client: ScreenRecordingAuthorizationClient,
        requestHistory: ScreenRecordingAuthorizationRequestHistoryStoring
    ) {
        self.client = client
        self.requestHistory = requestHistory

        let launchAccess = client.preflightAccess()
        self.launchHadAccess = launchAccess
        self.state = Self.state(
            preflightAccess: launchAccess,
            launchHadAccess: launchAccess,
            hasRequestedAccess: requestHistory.hasRequestedAccess
        )
    }

    /// Starts the service without requesting access. Preflight is a silent
    /// observation and is intentionally separate from the user action below.
    func start() {
        refresh()
    }

    /// Re-reads TCC state after the app becomes active. A transition from no
    /// access at process launch to access now requires a restart before this
    /// app claims that capture is usable.
    func refresh() {
        state = Self.state(
            preflightAccess: client.preflightAccess(),
            launchHadAccess: launchHadAccess,
            hasRequestedAccess: requestHistory.hasRequestedAccess
        )
    }

    /// This is the only service method that may call the native request API.
    /// The Home permission card invokes it from an explicit user button.
    @discardableResult
    func requestAccess() -> Bool {
        guard state == .notRequested else { return false }

        requestHistory.markRequestStarted()
        let didReceiveAccess = client.requestAccess()
        if didReceiveAccess {
            state = launchHadAccess ? .authorized : .restartRequired
        } else {
            state = .denied
        }
        return didReceiveAccess
    }

    private static func state(
        preflightAccess: Bool,
        launchHadAccess: Bool,
        hasRequestedAccess: Bool
    ) -> ScreenRecordingAuthorizationState {
        if preflightAccess {
            return launchHadAccess ? .authorized : .restartRequired
        }

        if launchHadAccess || hasRequestedAccess {
            return .denied
        }

        return .notRequested
    }
}
