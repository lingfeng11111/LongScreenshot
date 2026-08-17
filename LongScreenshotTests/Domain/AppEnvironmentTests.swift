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
            registrationStore: store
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
            registrationStore: InMemoryAutomaticLoginItemRegistrationStore()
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
            registrationStore: store
        )

        firstEnvironment.start()

        XCTAssertEqual(firstService.registerCallCount, 1)
        XCTAssertTrue(store.state.automaticRegistrationAttempted)
        XCTAssertTrue(store.state.observedManagedLoginItemState)

        firstService.status = .notRegistered

        let secondService = FakeLoginItemService(status: .notRegistered, registrationError: nil)
        let secondEnvironment = AppEnvironment(
            loginItemService: secondService,
            registrationStore: store
        )

        secondEnvironment.start()

        XCTAssertEqual(secondService.registerCallCount, 0)
        XCTAssertEqual(secondEnvironment.loginItemState.status, .notRegistered)
        XCTAssertTrue(secondEnvironment.automaticRegistrationAttempted)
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
