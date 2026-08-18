import XCTest
@testable import LongScreenshot

@MainActor
final class ScreenRecordingAuthorizationServiceTests: XCTestCase {
    func testPreflightFalseWithoutHistoryIsNotRequested() {
        let client = FakeScreenRecordingAuthorizationClient(preflightValues: [false])
        let history = FakeScreenRecordingAuthorizationHistory()
        let service = ScreenRecordingAuthorizationService(
            client: client,
            requestHistory: history
        )

        service.start()

        XCTAssertEqual(service.state, .notRequested)
        XCTAssertEqual(client.requestCallCount, 0)
    }

    func testPreflightFalseWithRequestHistoryIsDenied() {
        let client = FakeScreenRecordingAuthorizationClient(preflightValues: [false])
        let history = FakeScreenRecordingAuthorizationHistory(hasRequestedAccess: true)
        let service = ScreenRecordingAuthorizationService(
            client: client,
            requestHistory: history
        )

        service.start()

        XCTAssertEqual(service.state, .denied)
        XCTAssertEqual(client.requestCallCount, 0)
    }

    func testLaunchPreflightTrueIsAuthorized() {
        let client = FakeScreenRecordingAuthorizationClient(preflightValues: [true])
        let service = ScreenRecordingAuthorizationService(
            client: client,
            requestHistory: FakeScreenRecordingAuthorizationHistory()
        )

        service.start()

        XCTAssertEqual(service.state, .authorized)
        XCTAssertEqual(client.requestCallCount, 0)
    }

    func testExplicitRequestTrueAfterUnclearedLaunchBecomesRestartRequired() {
        let client = FakeScreenRecordingAuthorizationClient(
            preflightValues: [false],
            requestResult: true
        )
        let history = FakeScreenRecordingAuthorizationHistory()
        let service = ScreenRecordingAuthorizationService(
            client: client,
            requestHistory: history
        )
        service.start()

        XCTAssertTrue(service.requestAccess())
        XCTAssertEqual(service.state, .restartRequired)
        XCTAssertTrue(history.hasRequestedAccess)
        XCTAssertEqual(client.requestCallCount, 1)
    }

    func testExplicitRequestFalseBecomesDenied() {
        let client = FakeScreenRecordingAuthorizationClient(
            preflightValues: [false],
            requestResult: false
        )
        let history = FakeScreenRecordingAuthorizationHistory()
        let service = ScreenRecordingAuthorizationService(
            client: client,
            requestHistory: history
        )
        service.start()

        XCTAssertFalse(service.requestAccess())
        XCTAssertEqual(service.state, .denied)
        XCTAssertTrue(history.hasRequestedAccess)
        XCTAssertEqual(client.requestCallCount, 1)
    }

    func testForegroundRefreshAfterLaunchWithoutAccessRequiresRestart() {
        let client = FakeScreenRecordingAuthorizationClient(
            preflightValues: [false, false, true]
        )
        let service = ScreenRecordingAuthorizationService(
            client: client,
            requestHistory: FakeScreenRecordingAuthorizationHistory()
        )

        service.start()
        XCTAssertEqual(service.state, .notRequested)
        XCTAssertEqual(client.requestCallCount, 0)

        service.refresh()

        XCTAssertEqual(service.state, .restartRequired)
        XCTAssertEqual(client.requestCallCount, 0)
    }

    func testStartAndRefreshNeverRequestAccess() {
        let client = FakeScreenRecordingAuthorizationClient(
            preflightValues: [false, false, false]
        )
        let service = ScreenRecordingAuthorizationService(
            client: client,
            requestHistory: FakeScreenRecordingAuthorizationHistory()
        )

        service.start()
        service.refresh()

        XCTAssertEqual(client.requestCallCount, 0)
        XCTAssertEqual(service.state, .notRequested)
    }

    func testUserDefaultsHistoryStoresOnlyRequestMarker() {
        let defaults = UserDefaults(
            suiteName: "LongScreenshotTests.ScreenRecordingAuthorization"
        )!
        let suiteName = "LongScreenshotTests.ScreenRecordingAuthorization"
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let history = UserDefaultsScreenRecordingAuthorizationRequestHistory(
            defaults: defaults
        )

        XCTAssertFalse(history.hasRequestedAccess)
        history.markRequestStarted()

        XCTAssertTrue(history.hasRequestedAccess)
        XCTAssertEqual(
            defaults.object(
                forKey: UserDefaultsScreenRecordingAuthorizationRequestHistory.requestStartedKey
            ) as? Bool,
            true
        )
        let businessKeys = Set(
            (defaults.persistentDomain(forName: suiteName) ?? [:]).keys
        )
        XCTAssertEqual(
            businessKeys,
            Set([UserDefaultsScreenRecordingAuthorizationRequestHistory.requestStartedKey])
        )
    }
}

@MainActor
private final class FakeScreenRecordingAuthorizationClient:
    ScreenRecordingAuthorizationClient {
    private var preflightValues: [Bool]
    private let requestResult: Bool

    private(set) var preflightCallCount = 0
    private(set) var requestCallCount = 0

    init(
        preflightValues: [Bool],
        requestResult: Bool = false
    ) {
        self.preflightValues = preflightValues
        self.requestResult = requestResult
    }

    func preflightAccess() -> Bool {
        preflightCallCount += 1
        if preflightValues.count > 1 {
            return preflightValues.removeFirst()
        }
        return preflightValues.first ?? false
    }

    func requestAccess() -> Bool {
        requestCallCount += 1
        return requestResult
    }
}

@MainActor
private final class FakeScreenRecordingAuthorizationHistory:
    ScreenRecordingAuthorizationRequestHistoryStoring {
    private(set) var hasRequestedAccess: Bool

    init(hasRequestedAccess: Bool = false) {
        self.hasRequestedAccess = hasRequestedAccess
    }

    func markRequestStarted() {
        hasRequestedAccess = true
    }
}
