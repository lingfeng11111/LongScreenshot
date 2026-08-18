import Foundation

enum ScreenRecordingAuthorizationUITestScenario: String, Sendable {
    case notRequested = "not-requested"
    case denied
    case authorized
    case restartRequired = "restart-required"

    init(arguments: [String]) {
        if arguments.contains("--ui-testing-screen-recording-authorized") {
            self = .authorized
        } else if arguments.contains("--ui-testing-screen-recording-denied") {
            self = .denied
        } else if arguments.contains("--ui-testing-screen-recording-restart-required") {
            self = .restartRequired
        } else {
            self = .notRequested
        }
    }

    var initialPreflightAccess: Bool {
        self == .authorized ? true : false
    }

    var refreshedPreflightAccess: Bool {
        self == .authorized || self == .restartRequired
    }

    var initiallyHasRequestedAccess: Bool {
        self == .denied || self == .restartRequired
    }
}

/// Explicitly injected only for --ui-testing launches. It never calls TCC or
/// Core Graphics and supplies a deterministic preflight sequence for UI text.
@MainActor
final class UITestScreenRecordingAuthorizationClient:
    ScreenRecordingAuthorizationClient {
    private let scenario: ScreenRecordingAuthorizationUITestScenario
    private var preflightCallCount = 0

    private(set) var requestCallCount = 0

    init(scenario: ScreenRecordingAuthorizationUITestScenario) {
        self.scenario = scenario
    }

    func preflightAccess() -> Bool {
        preflightCallCount += 1
        return preflightCallCount == 1
            ? scenario.initialPreflightAccess
            : scenario.refreshedPreflightAccess
    }

    func requestAccess() -> Bool {
        requestCallCount += 1
        return false
    }
}

@MainActor
final class UITestScreenRecordingAuthorizationRequestHistory:
    ScreenRecordingAuthorizationRequestHistoryStoring {
    private(set) var hasRequestedAccess: Bool

    init(scenario: ScreenRecordingAuthorizationUITestScenario) {
        self.hasRequestedAccess = scenario.initiallyHasRequestedAccess
    }

    func markRequestStarted() {
        hasRequestedAccess = true
    }
}
