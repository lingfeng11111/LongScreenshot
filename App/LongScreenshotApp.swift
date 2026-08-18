import SwiftUI

@main
struct LongScreenshotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    @State
    private var environment: AppEnvironment

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let launchMode = LongScreenshotLaunchMode(arguments: arguments)
        let isUITestLaunch = launchMode.isUITestLaunch
        let selectionPresenter: SelectionOverlayPresenting? =
            arguments.contains("--ui-testing-selection-result")
            ? UITestSelectionOverlayPresenter()
            : nil
        let waitingPresenter: WaitingForScrollPresenting? =
            arguments.contains("--ui-testing-selection-result")
            ? UITestWaitingForScrollPresenter()
            : nil
        let screenRecordingAuthorizationClient: ScreenRecordingAuthorizationClient?
        let screenRecordingAuthorizationRequestHistory: ScreenRecordingAuthorizationRequestHistoryStoring?
        if isUITestLaunch {
            let scenario = ScreenRecordingAuthorizationUITestScenario(arguments: arguments)
            screenRecordingAuthorizationClient =
                UITestScreenRecordingAuthorizationClient(scenario: scenario)
            screenRecordingAuthorizationRequestHistory =
                UITestScreenRecordingAuthorizationRequestHistory(scenario: scenario)
        } else {
            screenRecordingAuthorizationClient = nil
            screenRecordingAuthorizationRequestHistory = nil
        }
        let globalHotKeyStore: GlobalHotKeyStoring? = isUITestLaunch
            ? UITestGlobalHotKeyStore()
            : nil
        _environment = State(
            wrappedValue: AppEnvironment(
                loginItemService: SMAppServiceLoginItemService(),
                registrationStore: UserDefaultsAutomaticLoginItemRegistrationStore(),
                automaticallyRegisterLoginItem: launchMode.automaticallyRegisterLoginItem,
                globalHotKeyStore: globalHotKeyStore,
                automaticallyRegisterGlobalHotKey: launchMode.automaticallyRegisterGlobalHotKey,
                selectionPresenter: selectionPresenter,
                waitingPresenter: waitingPresenter,
                screenRecordingAuthorizationClient: screenRecordingAuthorizationClient,
                screenRecordingAuthorizationRequestHistory: screenRecordingAuthorizationRequestHistory,
                isUITestLaunch: isUITestLaunch
            )
        )
    }

    var body: some Scene {
        Window("LongScreenshot", id: "home") {
            HomeScene(router: appDelegate.router) {
                appDelegate.terminate()
            }
            .environment(environment)
            .onAppear {
                appDelegate.installTerminationHandler {
                    environment.stop()
                }
            }
        }
        .defaultSize(width: 560, height: 620)
        .commands {
            CommandGroup(replacing: .appTermination) {
                Button("Quit LongScreenshot", role: .destructive) {
                    appDelegate.terminate()
                }
                .keyboardShortcut("q")
            }
        }
    }
}
