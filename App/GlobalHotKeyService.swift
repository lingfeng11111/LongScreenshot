import Foundation
import Observation

enum GlobalHotKeyRegistrationState: Equatable, Sendable {
    case disabled
    case registered
    case failed
}

enum GlobalHotKeyTriggerState: Equatable, Sendable {
    case idle
    case hotKeyTriggeredWaitingForSelection
}

@MainActor
@Observable
final class GlobalHotKeyService {
    private(set) var shortcut: GlobalHotKey
    private(set) var activeShortcut: GlobalHotKey?
    private(set) var registrationState: GlobalHotKeyRegistrationState = .disabled
    private(set) var triggerState: GlobalHotKeyTriggerState = .idle
    private(set) var triggerCount = 0
    private(set) var lastErrorMessage: String?
    private(set) var pendingCleanupRegistrationCount = 0

    @ObservationIgnored
    var onHotKeyTriggered: (() -> Void)?

    private let registrar: GlobalHotKeyRegistering
    private let store: GlobalHotKeyStoring
    private let automaticallyRegister: Bool

    private var activeRegistrationToken: GlobalHotKeyRegistrationToken?
    private var liveRegistrationTokens: Set<GlobalHotKeyRegistrationToken> = []
    private var didStart = false

    init(
        registrar: GlobalHotKeyRegistering,
        store: GlobalHotKeyStoring,
        automaticallyRegister: Bool = true
    ) {
        self.registrar = registrar
        self.store = store
        self.automaticallyRegister = automaticallyRegister

        let persistedShortcut = store.load()
        self.shortcut = persistedShortcut?.isValid == true
            ? persistedShortcut!
            : .defaultShortcut
    }

    var shortcutStatusTitle: String {
        switch registrationState {
        case .disabled:
            return "Shortcut registration is disabled for this UI test launch"
        case .registered:
            return "Global shortcut is ready"
        case .failed:
            return "Global shortcut registration failed"
        }
    }

    var shortcutStatusDetail: String {
        switch registrationState {
        case .disabled:
            return "Normal launches register \(shortcut.displayValue); this test launch does not change global hotkey state."
        case .registered:
            return "Press \(shortcut.displayValue) from any app to prepare the next selection step."
        case .failed:
            if activeShortcut != nil {
                return "The previous valid shortcut remains active.\(lastErrorMessage.map { " \($0)" } ?? "")"
            }
            return lastErrorMessage ?? "The shortcut is not active."
        }
    }

    func start() {
        guard !didStart else { return }
        didStart = true

        if !liveRegistrationTokens.isEmpty {
            if let failureMessage = releaseAllLiveRegistrations() {
                activeRegistrationToken = nil
                activeShortcut = nil
                didStart = false
                recordFailure(
                    GlobalHotKeyError.unregistrationFailed(failureMessage)
                )
                refreshPendingCleanupCount()
                return
            }
            activeRegistrationToken = nil
            activeShortcut = nil
        }

        guard automaticallyRegister else {
            registrationState = .disabled
            return
        }

        registerInitialShortcut()
    }

    @discardableResult
    func updateShortcut(_ candidate: GlobalHotKey) -> Bool {
        guard candidate.isValid else {
            recordFailure(GlobalHotKeyError.invalidShortcut)
            return false
        }

        guard candidate != shortcut || registrationState != .registered else {
            return true
        }

        guard didStart else {
            shortcut = candidate
            return true
        }

        guard automaticallyRegister else {
            shortcut = candidate
            registrationState = .disabled
            lastErrorMessage = nil
            return true
        }

        guard releasePendingCleanupRegistrations() else {
            return false
        }

        do {
            // Keep the previous registration alive until the candidate has
            // successfully registered. The token also becomes the native
            // EventHotKeyID used by the single Carbon event handler.
            let candidateToken = try registerWithNativeAdapter(candidate)
            liveRegistrationTokens.insert(candidateToken)
            refreshPendingCleanupCount()

            if let previousToken = activeRegistrationToken {
                do {
                    try registrar.unregister(previousToken)
                    liveRegistrationTokens.remove(previousToken)
                } catch let oldReleaseError {
                    // The old shortcut is still registered. Clean up the
                    // candidate and preserve the previous valid configuration.
                    do {
                        try registrar.unregister(candidateToken)
                        liveRegistrationTokens.remove(candidateToken)
                        recordFailure(
                            GlobalHotKeyError.unregistrationFailed(
                                oldReleaseError.localizedDescription
                            )
                        )
                    } catch let candidateCleanupError {
                        // Both native tokens remain live and are retained in
                        // liveRegistrationTokens for a later cleanup retry.
                        recordFailure(
                            GlobalHotKeyError.unregistrationFailed(
                                "The previous shortcut could not be released (\(oldReleaseError.localizedDescription)); the candidate shortcut also needs cleanup (\(candidateCleanupError.localizedDescription))."
                            )
                        )
                    }
                    refreshPendingCleanupCount()
                    return false
                }
            }

            activeRegistrationToken = candidateToken
            activeShortcut = candidate
            shortcut = candidate
            registrationState = .registered
            lastErrorMessage = nil
            refreshPendingCleanupCount()
            store.save(candidate)
            return true
        } catch {
            recordFailure(error)
            return false
        }
    }

    @discardableResult
    func restoreDefaultShortcut() -> Bool {
        updateShortcut(.defaultShortcut)
    }

    func resetTriggerStatus() {
        triggerState = .idle
    }

    /// Releases both the active token and any candidate tokens retained after
    /// a degraded rollback. Failed releases stay tracked for a later retry.
    func stop() {
        didStart = false
        let failureMessage = releaseAllLiveRegistrations()
        activeRegistrationToken = nil
        activeShortcut = nil

        if let failureMessage {
            registrationState = .failed
            lastErrorMessage = failureMessage
        } else {
            registrationState = .disabled
            lastErrorMessage = nil
        }
        refreshPendingCleanupCount()
    }

    // This is intentionally an event/state boundary only. Selection and
    // ScreenCaptureKit are later slices and are not entered here.
    func handleHotKeyTriggered() {
        guard didStart, activeRegistrationToken != nil else { return }
        triggerCount += 1
        triggerState = .hotKeyTriggeredWaitingForSelection
        onHotKeyTriggered?()
    }

    private func registerInitialShortcut() {
        do {
            let token = try registerWithNativeAdapter(shortcut)
            liveRegistrationTokens.insert(token)
            activeRegistrationToken = token
            activeShortcut = shortcut
            registrationState = .registered
            lastErrorMessage = nil
            refreshPendingCleanupCount()
            store.save(shortcut)
        } catch {
            recordFailure(error)
        }
    }

    private func registerWithNativeAdapter(
        _ candidate: GlobalHotKey
    ) throws -> GlobalHotKeyRegistrationToken {
        try registrar.register(candidate) { [weak self] in
            self?.handleHotKeyTriggered()
        }
    }

    private func recordFailure(_ error: Error) {
        registrationState = .failed
        let message = error.localizedDescription
        lastErrorMessage = message.isEmpty
            ? "The system did not provide additional details."
            : message
    }

    @discardableResult
    private func releasePendingCleanupRegistrations() -> Bool {
        let pendingTokens = liveRegistrationTokens.filter {
            $0 != activeRegistrationToken
        }
        guard !pendingTokens.isEmpty else { return true }

        var failureMessages: [String] = []
        for token in pendingTokens {
            do {
                try registrar.unregister(token)
                liveRegistrationTokens.remove(token)
            } catch {
                failureMessages.append(error.localizedDescription)
            }
        }
        refreshPendingCleanupCount()

        guard failureMessages.isEmpty else {
            recordFailure(
                GlobalHotKeyError.unregistrationFailed(
                    "A previous shortcut registration still needs cleanup: \(failureMessages.joined(separator: "; "))"
                )
            )
            return false
        }
        return true
    }

    @discardableResult
    private func releaseAllLiveRegistrations() -> String? {
        var failureMessages: [String] = []
        for token in Array(liveRegistrationTokens) {
            do {
                try registrar.unregister(token)
                liveRegistrationTokens.remove(token)
            } catch {
                failureMessages.append(error.localizedDescription)
            }
        }
        refreshPendingCleanupCount()
        guard !failureMessages.isEmpty else { return nil }
        return "Shortcut registrations still need cleanup: \(failureMessages.joined(separator: "; "))"
    }

    private func refreshPendingCleanupCount() {
        pendingCleanupRegistrationCount = liveRegistrationTokens.filter {
            $0 != activeRegistrationToken
        }.count
    }
}
