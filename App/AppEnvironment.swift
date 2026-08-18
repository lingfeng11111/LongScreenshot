import Foundation
import Observation
import OSLog

enum AppRuntimeStatus: Equatable, Sendable {
    case running
}

@MainActor
@Observable
final class AppEnvironment {
    private(set) var appStatus: AppRuntimeStatus = .running
    private(set) var loginItemState: LoginItemState
    private(set) var settingsErrorMessage: String?
    let globalHotKeyService: GlobalHotKeyService
    let selectionService: SelectionService
    let screenRecordingAuthorizationService: ScreenRecordingAuthorizationService
    let isUITestLaunch: Bool

    private let loginItemService: LoginItemServicing
    private let registrationStore: AutomaticLoginItemRegistrationStoring

    private let automaticallyRegisterLoginItem: Bool

    private var didStart = false

    private(set) var automaticRegistrationAttempted = false

    private let logger = Logger(
        subsystem: "com.lingfeng.LongScreenshot",
        category: "login-item"
    )

    init(
        loginItemService: LoginItemServicing,
        registrationStore: AutomaticLoginItemRegistrationStoring,
        automaticallyRegisterLoginItem: Bool = true,
        globalHotKeyRegistrar: GlobalHotKeyRegistering? = nil,
        globalHotKeyStore: GlobalHotKeyStoring? = nil,
        automaticallyRegisterGlobalHotKey: Bool = false,
        selectionPresenter: SelectionOverlayPresenting? = nil,
        waitingPresenter: WaitingForScrollPresenting? = nil,
        screenRecordingAuthorizationClient: ScreenRecordingAuthorizationClient? = nil,
        screenRecordingAuthorizationRequestHistory: ScreenRecordingAuthorizationRequestHistoryStoring? = nil,
        isUITestLaunch: Bool = false
    ) {
        self.loginItemService = loginItemService
        self.registrationStore = registrationStore
        self.automaticallyRegisterLoginItem = automaticallyRegisterLoginItem
        self.isUITestLaunch = isUITestLaunch

        let createdGlobalHotKeyService = GlobalHotKeyService(
            registrar: globalHotKeyRegistrar ?? NativeGlobalHotKeyRegistrar(),
            store: globalHotKeyStore ?? UserDefaultsGlobalHotKeyStore(),
            automaticallyRegister: automaticallyRegisterGlobalHotKey
        )
        let createdSelectionService = SelectionService(
            presenter: selectionPresenter ?? NativeSelectionOverlayPresenter(),
            waitingPresenter: waitingPresenter ?? NativeWaitingForScrollPresenter(),
            isUITestLaunch: isUITestLaunch
        )
        let createdScreenRecordingAuthorizationService = ScreenRecordingAuthorizationService(
            client: screenRecordingAuthorizationClient
                ?? NativeScreenRecordingAuthorizationClient(),
            requestHistory: screenRecordingAuthorizationRequestHistory
                ?? UserDefaultsScreenRecordingAuthorizationRequestHistory()
        )
        self.globalHotKeyService = createdGlobalHotKeyService
        self.selectionService = createdSelectionService
        self.screenRecordingAuthorizationService = createdScreenRecordingAuthorizationService
        createdGlobalHotKeyService.onHotKeyTriggered = {
            [weak createdGlobalHotKeyService, weak createdSelectionService] in
            createdSelectionService?.handleHotKeyTriggered()
            // SelectionService owns the actual outcome, including a visible
            // presentation error. The hot-key service only reports the
            // transient trigger and must not leave that trigger state stale
            // after the callback returns.
            createdGlobalHotKeyService?.resetTriggerStatus()
        }

        self.automaticRegistrationAttempted = registrationStore.state.automaticRegistrationAttempted
        self.loginItemState = LoginItemState(status: loginItemService.currentStatus())
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        globalHotKeyService.start()
        screenRecordingAuthorizationService.start()
        refreshLoginItemStatus()

        let persistedState = registrationStore.state
        automaticRegistrationAttempted = persistedState.automaticRegistrationAttempted

        guard automaticallyRegisterLoginItem else {
            logger.debug("Automatic login item registration is disabled for this launch")
            return
        }

        guard LoginItemRegistrationPolicy.decision(
            for: loginItemState.status,
            hasAttemptedRegistration: persistedState.automaticRegistrationAttempted,
            hasObservedManagedLoginItemState: persistedState.observedManagedLoginItemState
        ) == .register else {
            return
        }

        registrationStore.markAutomaticRegistrationAttempted()
        automaticRegistrationAttempted = true

        do {
            try loginItemService.register()
            refreshLoginItemStatus()
            logger.info("Login item registration request completed")
        } catch {
            let currentStatus = loginItemService.currentStatus()
            let message = error.localizedDescription.isEmpty
                ? "The system did not provide additional details."
                : error.localizedDescription
            loginItemState = LoginItemState(
                status: currentStatus,
                lastErrorMessage: message
            )
            recordManagedLoginItemStateIfNeeded()
            logger.error("Login item registration failed: \(message, privacy: .public)")
        }
    }

    func stop() {
        selectionService.stop()
        globalHotKeyService.stop()
    }

    func refreshLoginItemStatus() {
        let currentStatus = loginItemService.currentStatus()
        let previousError = loginItemState.lastErrorMessage
        loginItemState = LoginItemState(
            status: currentStatus,
            lastErrorMessage: currentStatus == .enabled ? nil : previousError
        )
        recordManagedLoginItemStateIfNeeded()
    }

    private func recordManagedLoginItemStateIfNeeded() {
        guard loginItemState.status == .enabled || loginItemState.status == .requiresApproval else {
            return
        }

        registrationStore.markManagedLoginItemStateObserved()
    }

    @discardableResult
    func openLoginItemsSettings() -> Bool {
        let didOpen = loginItemService.openLoginItemsSettings()
        settingsErrorMessage = didOpen
            ? nil
            : "macOS could not open Login Items settings. You can open System Settings and choose General > Login Items manually."
        return didOpen
    }

    func dismissSettingsError() {
        settingsErrorMessage = nil
    }
}
