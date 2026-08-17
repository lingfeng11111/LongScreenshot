import XCTest
@testable import LongScreenshot

@MainActor
final class GlobalHotKeyServiceTests: XCTestCase {
    func testDefaultShortcutHasExpectedValue() {
        XCTAssertEqual(GlobalHotKey.defaultShortcut.displayValue, "⇧⌘2")
        XCTAssertTrue(GlobalHotKey.defaultShortcut.isValid)
        XCTAssertEqual(
            GlobalHotKey(keyCode: 22, modifiers: [.command]).displayValue,
            "⌘6"
        )
        XCTAssertEqual(
            GlobalHotKey(keyCode: 23, modifiers: [.command]).displayValue,
            "⌘5"
        )
        XCTAssertFalse(GlobalHotKey(keyCode: 24, modifiers: [.command]).isValid)
        XCTAssertFalse(GlobalHotKey(keyCode: 100, modifiers: [.command]).isValid)
    }

    func testShiftOnlyModifierIsRejected() {
        XCTAssertFalse(GlobalHotKeyModifiers.shift.isValid)
        XCTAssertFalse(GlobalHotKey(keyCode: 19, modifiers: [.shift]).isValid)
    }

    func testStartRegistersAndPersistsDefaultShortcut() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let store = InMemoryGlobalHotKeyStore()
        let service = GlobalHotKeyService(
            registrar: registrar,
            store: store
        )

        service.start()

        XCTAssertEqual(service.registrationState, .registered)
        XCTAssertEqual(service.activeShortcut, .defaultShortcut)
        XCTAssertEqual(store.value, .defaultShortcut)
        XCTAssertEqual(registrar.registeredHotKeys, [.defaultShortcut])
    }

    func testNativeTriggerPublishesWaitingForSelectionStateAndCount() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let service = GlobalHotKeyService(
            registrar: registrar,
            store: InMemoryGlobalHotKeyStore()
        )
        service.start()

        registrar.triggerLastRegisteredHotKey()

        XCTAssertEqual(service.triggerState, .hotKeyTriggeredWaitingForSelection)
        XCTAssertEqual(service.triggerCount, 1)
    }

    func testCandidateRegistersBeforePreviousTokenIsUnregistered() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let store = InMemoryGlobalHotKeyStore()
        let service = GlobalHotKeyService(registrar: registrar, store: store)
        service.start()
        registrar.operations.removeAll()

        let candidate = GlobalHotKey(keyCode: 20, modifiers: [.shift, .command])
        XCTAssertTrue(service.updateShortcut(candidate))

        XCTAssertEqual(
            registrar.operations,
            [
                .register(candidate, token: GlobalHotKeyRegistrationToken(rawValue: 2)),
                .unregister(GlobalHotKeyRegistrationToken(rawValue: 1))
            ]
        )
        XCTAssertEqual(service.activeShortcut, candidate)
        XCTAssertEqual(store.value, candidate)
    }

    func testRegistrationConflictKeepsPreviousShortcutAndPreference() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let store = InMemoryGlobalHotKeyStore()
        let service = GlobalHotKeyService(registrar: registrar, store: store)
        service.start()
        registrar.operations.removeAll()
        registrar.registerError = FakeGlobalHotKeyError.conflict

        let candidate = GlobalHotKey(keyCode: 20, modifiers: [.shift, .command])
        XCTAssertFalse(service.updateShortcut(candidate))

        XCTAssertEqual(service.shortcut, .defaultShortcut)
        XCTAssertEqual(service.activeShortcut, .defaultShortcut)
        XCTAssertEqual(store.value, .defaultShortcut)
        XCTAssertEqual(service.registrationState, .failed)
        XCTAssertEqual(
            registrar.operations,
            [.register(candidate, token: GlobalHotKeyRegistrationToken(rawValue: 2))]
        )
    }

    func testFailureToReleasePreviousTokenKeepsOldShortcutAndCleansCandidate() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let store = InMemoryGlobalHotKeyStore()
        let service = GlobalHotKeyService(registrar: registrar, store: store)
        service.start()
        registrar.operations.removeAll()
        registrar.unregisterErrors[
            GlobalHotKeyRegistrationToken(rawValue: 1)
        ] = FakeGlobalHotKeyError.releaseFailed

        let candidate = GlobalHotKey(keyCode: 20, modifiers: [.shift, .command])
        XCTAssertFalse(service.updateShortcut(candidate))

        XCTAssertEqual(service.activeShortcut, .defaultShortcut)
        XCTAssertEqual(store.value, .defaultShortcut)
        XCTAssertEqual(service.pendingCleanupRegistrationCount, 0)
        XCTAssertEqual(
            registrar.operations,
            [
                .register(candidate, token: GlobalHotKeyRegistrationToken(rawValue: 2)),
                .unregister(GlobalHotKeyRegistrationToken(rawValue: 1)),
                .unregister(GlobalHotKeyRegistrationToken(rawValue: 2))
            ]
        )
    }

    func testRollbackCleanupFailureKeepsCandidateTokenTrackedAndReportsBothErrors() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let store = InMemoryGlobalHotKeyStore()
        let service = GlobalHotKeyService(registrar: registrar, store: store)
        service.start()
        registrar.operations.removeAll()
        registrar.unregisterErrors[
            GlobalHotKeyRegistrationToken(rawValue: 1)
        ] = FakeGlobalHotKeyError.releaseFailed
        registrar.unregisterErrors[
            GlobalHotKeyRegistrationToken(rawValue: 2)
        ] = FakeGlobalHotKeyError.candidateCleanupFailed

        let candidate = GlobalHotKey(keyCode: 20, modifiers: [.shift, .command])
        XCTAssertFalse(service.updateShortcut(candidate))

        XCTAssertEqual(service.activeShortcut, .defaultShortcut)
        XCTAssertEqual(service.shortcut, .defaultShortcut)
        XCTAssertEqual(store.value, .defaultShortcut)
        XCTAssertEqual(service.pendingCleanupRegistrationCount, 1)
        XCTAssertTrue(service.lastErrorMessage?.contains("previous shortcut") == true)
        XCTAssertTrue(service.lastErrorMessage?.contains("candidate shortcut") == true)
        XCTAssertTrue(service.lastErrorMessage?.contains("candidate cleanup failed") == true)
    }

    func testStopReleasesActiveRegistration() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let service = GlobalHotKeyService(
            registrar: registrar,
            store: InMemoryGlobalHotKeyStore()
        )
        service.start()
        registrar.operations.removeAll()

        service.stop()

        XCTAssertEqual(
            registrar.operations,
            [.unregister(GlobalHotKeyRegistrationToken(rawValue: 1))]
        )
        XCTAssertEqual(service.registrationState, .disabled)
        XCTAssertNil(service.activeShortcut)
        XCTAssertEqual(service.pendingCleanupRegistrationCount, 0)
    }

    func testStartRetriesTrackedCleanupAfterAnEarlierCleanupFailure() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let service = GlobalHotKeyService(
            registrar: registrar,
            store: InMemoryGlobalHotKeyStore()
        )
        service.start()

        registrar.unregisterErrors[
            GlobalHotKeyRegistrationToken(rawValue: 1)
        ] = FakeGlobalHotKeyError.releaseFailed
        registrar.unregisterErrors[
            GlobalHotKeyRegistrationToken(rawValue: 2)
        ] = FakeGlobalHotKeyError.candidateCleanupFailed
        let candidate = GlobalHotKey(keyCode: 20, modifiers: [.shift, .command])
        XCTAssertFalse(service.updateShortcut(candidate))
        XCTAssertEqual(service.pendingCleanupRegistrationCount, 1)

        // stop() also fails while both native tokens are unavailable, but it
        // must leave them tracked for a later lifecycle retry.
        service.stop()
        XCTAssertGreaterThan(service.pendingCleanupRegistrationCount, 0)

        // The first start attempt retries cleanup and fails. didStart must be
        // reset so this second start can retry after the native failure clears.
        service.start()
        XCTAssertEqual(service.registrationState, .failed)
        registrar.unregisterErrors.removeAll()

        service.start()
        XCTAssertEqual(service.registrationState, .registered)
        XCTAssertEqual(service.activeShortcut, .defaultShortcut)
        XCTAssertEqual(service.pendingCleanupRegistrationCount, 0)
    }

    func testInvalidPersistedShortcutFallsBackToDefault() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let store = InMemoryGlobalHotKeyStore(
            value: GlobalHotKey(keyCode: 255, modifiers: [])
        )
        let service = GlobalHotKeyService(registrar: registrar, store: store)

        XCTAssertEqual(service.shortcut, .defaultShortcut)
        service.start()

        XCTAssertEqual(registrar.registeredHotKeys, [.defaultShortcut])
        XCTAssertEqual(store.value, .defaultShortcut)
    }

    func testRestoreDefaultReRegistersAndPersistsDefault() {
        let custom = GlobalHotKey(keyCode: 20, modifiers: [.option, .command])
        let registrar = FakeGlobalHotKeyRegistrar()
        let store = InMemoryGlobalHotKeyStore(value: custom)
        let service = GlobalHotKeyService(registrar: registrar, store: store)
        service.start()

        XCTAssertTrue(service.restoreDefaultShortcut())

        XCTAssertEqual(service.shortcut, .defaultShortcut)
        XCTAssertEqual(service.activeShortcut, .defaultShortcut)
        XCTAssertEqual(store.value, .defaultShortcut)
    }

    func testDisabledLaunchDoesNotRegisterOrPublishTrigger() {
        let registrar = FakeGlobalHotKeyRegistrar()
        let service = GlobalHotKeyService(
            registrar: registrar,
            store: InMemoryGlobalHotKeyStore(),
            automaticallyRegister: false
        )

        service.start()
        service.handleHotKeyTriggered()

        XCTAssertEqual(service.registrationState, .disabled)
        XCTAssertEqual(service.triggerState, .idle)
        XCTAssertEqual(service.triggerCount, 0)
        XCTAssertTrue(registrar.operations.isEmpty)
    }
}

@MainActor
final class UserDefaultsGlobalHotKeyStoreTests: XCTestCase {
    private let defaults = UserDefaults(suiteName: "LongScreenshotTests.GlobalHotKeyStore")!

    override func setUp() {
        super.setUp()
        defaults.removePersistentDomain(forName: "LongScreenshotTests.GlobalHotKeyStore")
    }

    func testValidShortcutRoundTripsThroughUserDefaults() {
        let store = UserDefaultsGlobalHotKeyStore(defaults: defaults)

        store.save(.defaultShortcut)

        XCTAssertEqual(store.load(), .defaultShortcut)
    }

    func testCorruptOrInvalidShortcutIsIgnored() throws {
        let store = UserDefaultsGlobalHotKeyStore(defaults: defaults)
        store.save(.defaultShortcut)
        defaults.set(Data("not-json".utf8), forKey: "com.lingfeng.LongScreenshot.globalHotKey.v1")
        XCTAssertNil(store.load())

        let invalid = GlobalHotKey(keyCode: 255, modifiers: [])
        defaults.set(try JSONEncoder().encode(invalid), forKey: "com.lingfeng.LongScreenshot.globalHotKey.v1")
        XCTAssertNil(store.load())
    }
}

@MainActor
private final class FakeGlobalHotKeyRegistrar: GlobalHotKeyRegistering {
    enum Operation: Equatable {
        case register(GlobalHotKey, token: GlobalHotKeyRegistrationToken)
        case unregister(GlobalHotKeyRegistrationToken)
    }

    var registerError: Error?
    var unregisterError: Error?
    var unregisterErrors: [GlobalHotKeyRegistrationToken: Error] = [:]
    private(set) var nextTokenValue: UInt32 = 1
    private(set) var registeredHotKeys: [GlobalHotKey] = []
    var operations: [Operation] = []

    private var handlers: [GlobalHotKeyRegistrationToken: GlobalHotKeyHandler] = [:]

    func register(
        _ hotKey: GlobalHotKey,
        handler: @escaping GlobalHotKeyHandler
    ) throws -> GlobalHotKeyRegistrationToken {
        let token = GlobalHotKeyRegistrationToken(rawValue: nextTokenValue)
        nextTokenValue += 1
        operations.append(.register(hotKey, token: token))

        if let registerError {
            throw registerError
        }

        registeredHotKeys.append(hotKey)
        handlers[token] = handler
        return token
    }

    func unregister(_ token: GlobalHotKeyRegistrationToken) throws {
        operations.append(.unregister(token))
        if let unregisterError = unregisterErrors[token] {
            throw unregisterError
        }
        if let unregisterError {
            throw unregisterError
        }

        handlers.removeValue(forKey: token)
    }

    func triggerLastRegisteredHotKey() {
        guard let token = handlers.keys.sorted(by: { $0.rawValue < $1.rawValue }).last else {
            return
        }
        handlers[token]?()
    }
}

@MainActor
private final class InMemoryGlobalHotKeyStore: GlobalHotKeyStoring {
    var value: GlobalHotKey?

    init(value: GlobalHotKey? = nil) {
        self.value = value
    }

    func load() -> GlobalHotKey? {
        value
    }

    func save(_ hotKey: GlobalHotKey) {
        value = hotKey
    }
}

private enum FakeGlobalHotKeyError: LocalizedError {
    case conflict
    case releaseFailed
    case candidateCleanupFailed

    var errorDescription: String? {
        switch self {
        case .conflict:
            return "The candidate shortcut conflicts with another shortcut."
        case .releaseFailed:
            return "The previous shortcut could not be released."
        case .candidateCleanupFailed:
            return "The candidate cleanup failed."
        }
    }
}
