import AppKit

@MainActor
final class NativeWaitingForScrollPresenter: WaitingForScrollPresenting,
    CaptureExclusionWindowProviding {
    private let panelFactory: WaitingForScrollPanelFactory
    private let notificationCenter: NotificationCenter

    private var panel: WaitingForScrollPanelControlling?
    private var eventHandler: WaitingForScrollEventHandler?
    private var screenParametersObserver: NSObjectProtocol?
    private var sessionID: UUID?

    private(set) var isPresenting = false
    private(set) var lastFailureMessage: String?

    convenience init() {
        self.init(
            panelFactory: NativeWaitingForScrollPanelFactory(),
            notificationCenter: .default
        )
    }

    convenience init(panelFactory: WaitingForScrollPanelFactory) {
        self.init(panelFactory: panelFactory, notificationCenter: .default)
    }

    init(
        panelFactory: WaitingForScrollPanelFactory,
        notificationCenter: NotificationCenter
    ) {
        self.panelFactory = panelFactory
        self.notificationCenter = notificationCenter
    }

    var captureExclusionWindowDescriptors: [CaptureExclusionWindowDescriptor] {
        panel?.captureExclusionWindowDescriptor.map { [$0] } ?? []
    }

    @discardableResult
    func begin(
        for result: ScreenSelectionResult,
        onEvent: @escaping WaitingForScrollEventHandler
    ) -> Bool {
        guard !isPresenting else { return false }

        lastFailureMessage = nil
        let layout = WaitingForScrollFeedbackGeometry.layout(for: result)
        guard let newPanel = panelFactory.makePanel(
            for: result,
            layout: layout
        ) else {
            lastFailureMessage = "The waiting-for-scroll feedback could not be presented."
            return false
        }

        let newSessionID = UUID()
        panel = newPanel
        eventHandler = onEvent
        isPresenting = true
        sessionID = newSessionID
        startObservingScreenParameters(for: newSessionID)
        newPanel.show()
        return true
    }

    func cancel() {
        guard isPresenting else { return }
        finish(with: .cancelled)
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
        lastFailureMessage = "Display configuration changed while waiting for scroll."
        finish(with: .cancelled)
    }

    private func finish(with event: WaitingForScrollEvent) {
        guard isPresenting else { return }

        let panelToClose = panel
        let handler = eventHandler
        removeScreenParametersObserver()
        panel = nil
        eventHandler = nil
        sessionID = nil
        isPresenting = false

        panelToClose?.close()
        handler?(event)
    }
}
