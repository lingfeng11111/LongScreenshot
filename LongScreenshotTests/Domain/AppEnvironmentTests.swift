import XCTest
@testable import LongScreenshot

@MainActor
final class AppEnvironmentTests: XCTestCase {
    func testRegistrationFailureIsVisibleAndIsNotRetried() {
        let store = InMemoryAutomaticLoginItemRegistrationStore()
        let service = FakeLoginItemService(
            status: .notRegistered,
            registrationError: FakeLoginItemError.rejected
        )
        let environment = AppEnvironment(
            loginItemService: service,
            registrationStore: store,
            screenRecordingAuthorizationClient: FakeEnvironmentScreenRecordingAuthorizationClient(),
            screenRecordingAuthorizationRequestHistory: FakeEnvironmentScreenRecordingAuthorizationHistory()
        )

        environment.start()
        environment.start()

        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertEqual(environment.loginItemState.status, .notRegistered)
        XCTAssertEqual(environment.loginItemState.lastErrorMessage, "The login item request was rejected.")
        XCTAssertEqual(environment.appStatus, .running)
        XCTAssertTrue(store.state.automaticRegistrationAttempted)
    }

    func testSystemDisabledStateDoesNotCauseASecondRegistrationAttempt() {
        let service = FakeLoginItemService(status: .notRegistered, registrationError: nil)
        let environment = AppEnvironment(
            loginItemService: service,
            registrationStore: InMemoryAutomaticLoginItemRegistrationStore(),
            screenRecordingAuthorizationClient: FakeEnvironmentScreenRecordingAuthorizationClient(),
            screenRecordingAuthorizationRequestHistory: FakeEnvironmentScreenRecordingAuthorizationHistory()
        )

        environment.start()
        service.status = .notRegistered
        environment.refreshLoginItemStatus()
        environment.start()

        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertEqual(environment.loginItemState.status, .notRegistered)
    }

    func testRegistrationHistoryPreventsRetryAfterUserDisablesAcrossAppInstances() {
        let store = InMemoryAutomaticLoginItemRegistrationStore()
        let firstService = FakeLoginItemService(
            status: .notRegistered,
            registrationError: nil,
            statusAfterRegistration: .enabled
        )
        let firstEnvironment = AppEnvironment(
            loginItemService: firstService,
            registrationStore: store,
            screenRecordingAuthorizationClient: FakeEnvironmentScreenRecordingAuthorizationClient(),
            screenRecordingAuthorizationRequestHistory: FakeEnvironmentScreenRecordingAuthorizationHistory()
        )

        firstEnvironment.start()

        XCTAssertEqual(firstService.registerCallCount, 1)
        XCTAssertTrue(store.state.automaticRegistrationAttempted)
        XCTAssertTrue(store.state.observedManagedLoginItemState)

        firstService.status = .notRegistered

        let secondService = FakeLoginItemService(status: .notRegistered, registrationError: nil)
        let secondEnvironment = AppEnvironment(
            loginItemService: secondService,
            registrationStore: store,
            screenRecordingAuthorizationClient: FakeEnvironmentScreenRecordingAuthorizationClient(),
            screenRecordingAuthorizationRequestHistory: FakeEnvironmentScreenRecordingAuthorizationHistory()
        )

        secondEnvironment.start()

        XCTAssertEqual(secondService.registerCallCount, 0)
        XCTAssertEqual(secondEnvironment.loginItemState.status, .notRegistered)
        XCTAssertTrue(secondEnvironment.automaticRegistrationAttempted)
    }

    func testRegisteredGlobalHotKeyBeginsSelectionSession() {
        let registrar = FakeEnvironmentGlobalHotKeyRegistrar()
        let presenter = FakeEnvironmentSelectionPresenter()
        let environment = AppEnvironment(
            loginItemService: FakeLoginItemService(status: .enabled, registrationError: nil),
            registrationStore: InMemoryAutomaticLoginItemRegistrationStore(),
            automaticallyRegisterLoginItem: false,
            globalHotKeyRegistrar: registrar,
            globalHotKeyStore: InMemoryEnvironmentGlobalHotKeyStore(),
            automaticallyRegisterGlobalHotKey: true,
            selectionPresenter: presenter,
            screenRecordingAuthorizationClient: FakeEnvironmentScreenRecordingAuthorizationClient(),
            screenRecordingAuthorizationRequestHistory: FakeEnvironmentScreenRecordingAuthorizationHistory()
        )

        environment.start()
        registrar.trigger()

        XCTAssertEqual(environment.selectionService.state, .selecting)
        XCTAssertEqual(presenter.beginCallCount, 1)
        XCTAssertEqual(
            environment.globalHotKeyService.triggerState,
            .idle,
            "The transient trigger state must be reset after AppEnvironment forwards the event."
        )
    }

    func testGlobalHotKeyCallbackResetsTriggerAfterCancellingSelection() {
        let registrar = FakeEnvironmentGlobalHotKeyRegistrar()
        let presenter = FakeEnvironmentSelectionPresenter()
        let environment = AppEnvironment(
            loginItemService: FakeLoginItemService(status: .enabled, registrationError: nil),
            registrationStore: InMemoryAutomaticLoginItemRegistrationStore(),
            automaticallyRegisterLoginItem: false,
            globalHotKeyRegistrar: registrar,
            globalHotKeyStore: InMemoryEnvironmentGlobalHotKeyStore(),
            automaticallyRegisterGlobalHotKey: true,
            selectionPresenter: presenter,
            screenRecordingAuthorizationClient: FakeEnvironmentScreenRecordingAuthorizationClient(),
            screenRecordingAuthorizationRequestHistory: FakeEnvironmentScreenRecordingAuthorizationHistory()
        )

        environment.start()
        registrar.trigger()
        registrar.trigger()

        XCTAssertEqual(environment.selectionService.state, .idle)
        XCTAssertEqual(environment.globalHotKeyService.triggerState, .idle)
        XCTAssertEqual(presenter.cancelCallCount, 1)
    }

    func testHotKeyBeginFailureResetsTriggerAndLeavesSelectionErrorVisible() {
        let registrar = FakeEnvironmentGlobalHotKeyRegistrar()
        let presenter = FakeEnvironmentSelectionPresenter()
        presenter.beginResult = false
        presenter.lastFailureMessage = "No display metadata was available."
        let environment = AppEnvironment(
            loginItemService: FakeLoginItemService(status: .enabled, registrationError: nil),
            registrationStore: InMemoryAutomaticLoginItemRegistrationStore(),
            automaticallyRegisterLoginItem: false,
            globalHotKeyRegistrar: registrar,
            globalHotKeyStore: InMemoryEnvironmentGlobalHotKeyStore(),
            automaticallyRegisterGlobalHotKey: true,
            selectionPresenter: presenter,
            screenRecordingAuthorizationClient: FakeEnvironmentScreenRecordingAuthorizationClient(),
            screenRecordingAuthorizationRequestHistory: FakeEnvironmentScreenRecordingAuthorizationHistory()
        )

        environment.start()
        registrar.trigger()

        XCTAssertEqual(environment.selectionService.state, .idle)
        XCTAssertEqual(environment.globalHotKeyService.triggerState, .idle)
        XCTAssertEqual(
            environment.selectionService.lastPresentationErrorMessage,
            "No display metadata was available."
        )
    }
}

private enum FakeLoginItemError: LocalizedError {
    case rejected

    var errorDescription: String? {
        "The login item request was rejected."
    }
}

@MainActor
private final class FakeLoginItemService: LoginItemServicing {
    var status: LoginItemStatus
    let registrationError: Error?
    let statusAfterRegistration: LoginItemStatus?
    private(set) var registerCallCount = 0

    init(
        status: LoginItemStatus,
        registrationError: Error?,
        statusAfterRegistration: LoginItemStatus? = nil
    ) {
        self.status = status
        self.registrationError = registrationError
        self.statusAfterRegistration = statusAfterRegistration
    }

    func currentStatus() -> LoginItemStatus {
        status
    }

    func register() throws {
        registerCallCount += 1
        if let registrationError {
            throw registrationError
        }

        if let statusAfterRegistration {
            status = statusAfterRegistration
        }
    }

    func openLoginItemsSettings() -> Bool {
        true
    }
}

@MainActor
private final class InMemoryAutomaticLoginItemRegistrationStore: AutomaticLoginItemRegistrationStoring {
    private(set) var state: AutomaticLoginItemRegistrationState

    init(state: AutomaticLoginItemRegistrationState = AutomaticLoginItemRegistrationState(
        automaticRegistrationAttempted: false,
        observedManagedLoginItemState: false
    )) {
        self.state = state
    }

    func markAutomaticRegistrationAttempted() {
        state = AutomaticLoginItemRegistrationState(
            automaticRegistrationAttempted: true,
            observedManagedLoginItemState: state.observedManagedLoginItemState
        )
    }

    func markManagedLoginItemStateObserved() {
        state = AutomaticLoginItemRegistrationState(
            automaticRegistrationAttempted: state.automaticRegistrationAttempted,
            observedManagedLoginItemState: true
        )
    }
}

@MainActor
private final class FakeEnvironmentGlobalHotKeyRegistrar: GlobalHotKeyRegistering {
    private var handler: GlobalHotKeyHandler?

    func register(
        _ hotKey: GlobalHotKey,
        handler: @escaping GlobalHotKeyHandler
    ) throws -> GlobalHotKeyRegistrationToken {
        self.handler = handler
        return GlobalHotKeyRegistrationToken(rawValue: 1)
    }

    func unregister(_ token: GlobalHotKeyRegistrationToken) throws {}

    func trigger() {
        handler?()
    }
}

@MainActor
private final class InMemoryEnvironmentGlobalHotKeyStore: GlobalHotKeyStoring {
    private var value: GlobalHotKey?

    func load() -> GlobalHotKey? { value }

    func save(_ hotKey: GlobalHotKey) {
        value = hotKey
    }
}

@MainActor
private final class FakeEnvironmentSelectionPresenter: SelectionOverlayPresenting {
    private(set) var isPresenting = false
    private(set) var beginCallCount = 0
    private(set) var cancelCallCount = 0
    var lastFailureMessage: String?
    var beginResult = true

    func begin(onEvent: @escaping SelectionOverlayEventHandler) -> Bool {
        beginCallCount += 1
        guard beginResult else { return false }
        isPresenting = true
        return true
    }

    func cancel() {
        cancelCallCount += 1
        isPresenting = false
    }
}

@MainActor
private final class FakeEnvironmentScreenRecordingAuthorizationClient:
    ScreenRecordingAuthorizationClient {
    private(set) var requestCallCount = 0

    func preflightAccess() -> Bool { false }

    func requestAccess() -> Bool {
        requestCallCount += 1
        return false
    }
}

@MainActor
private final class FakeEnvironmentScreenRecordingAuthorizationHistory:
    ScreenRecordingAuthorizationRequestHistoryStoring {
    private(set) var hasRequestedAccess = false

    func markRequestStarted() {
        hasRequestedAccess = true
    }
}
