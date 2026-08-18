import AppKit

@MainActor
final class NativeSelectionOverlayPresenter: SelectionOverlayPresenting {
    private let screenProvider: DisplaySnapshotProviding
    private let panelFactory: SelectionOverlayPanelFactory
    private let notificationCenter: NotificationCenter

    private var panels: [SelectionOverlayPanelControlling] = []
    private var eventHandler: SelectionOverlayEventHandler?
    private var sessionID: UUID?
    private var screenParametersObserver: NSObjectProtocol?

    private(set) var isPresenting = false
    private(set) var lastFailureMessage: String?

    convenience init() {
        self.init(
            screenProvider: NSScreenSnapshotProvider(),
            panelFactory: NativeSelectionOverlayPanelFactory(),
            notificationCenter: .default
        )
    }

    convenience init(
        screenProvider: DisplaySnapshotProviding,
        panelFactory: SelectionOverlayPanelFactory
    ) {
        self.init(
            screenProvider: screenProvider,
            panelFactory: panelFactory,
            notificationCenter: .default
        )
    }

    init(
        screenProvider: DisplaySnapshotProviding,
        panelFactory: SelectionOverlayPanelFactory,
        notificationCenter: NotificationCenter
    ) {
        self.screenProvider = screenProvider
        self.panelFactory = panelFactory
        self.notificationCenter = notificationCenter
    }

    @discardableResult
    func begin(onEvent: @escaping SelectionOverlayEventHandler) -> Bool {
        guard !isPresenting else { return false }

        lastFailureMessage = nil
        let displays: [DisplaySnapshot]
        do {
            displays = try screenProvider.snapshots()
        } catch {
            lastFailureMessage = error.localizedDescription
            return false
        }
        guard !displays.isEmpty else {
            lastFailureMessage = "macOS reported no display for the selection overlay."
            return false
        }

        let newSessionID = UUID()
        isPresenting = true
        eventHandler = onEvent
        sessionID = newSessionID

        panels = displays.map { display in
            panelFactory.makePanel(for: display) { [weak self] event in
                self?.receive(event, sessionID: newSessionID)
            }
        }
        startObservingScreenParameters(for: newSessionID)
        panels.forEach { $0.show() }
        return true
    }

    func cancel() {
        guard isPresenting else { return }
        finish(with: .cancelled)
    }

    private func receive(
        _ event: SelectionOverlayEvent,
        sessionID: UUID
    ) {
        guard isPresenting, self.sessionID == sessionID else { return }

        switch event {
        case .tooSmall:
            eventHandler?(.tooSmall)
        case .cancelled, .completed:
            finish(with: event)
        }
    }

    private func startObservingScreenParameters(for sessionID: UUID) {
        guard screenParametersObserver == nil else { return }

        screenParametersObserver = notificationCenter.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleScreenParametersChanged(for: sessionID)
            }
        }
    }

    private func removeScreenParametersObserver() {
        guard let screenParametersObserver else { return }
        notificationCenter.removeObserver(screenParametersObserver)
        self.screenParametersObserver = nil
    }

    private func handleScreenParametersChanged(for observedSessionID: UUID) {
        guard isPresenting, sessionID == observedSessionID else { return }
        lastFailureMessage = "Display configuration changed during selection."
        finish(with: .cancelled)
    }

    private func finish(with event: SelectionOverlayEvent) {
        guard isPresenting else { return }

        let panelsToClose = panels
        let handler = eventHandler
        removeScreenParametersObserver()
        panels = []
        eventHandler = nil
        sessionID = nil
        isPresenting = false

        panelsToClose.forEach { $0.close() }
        handler?(event)
    }
}
