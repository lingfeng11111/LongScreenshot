import SwiftUI

@main
struct LongScreenshotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    @State
    private var environment: AppEnvironment

    init() {
        let isUITestLaunch = ProcessInfo.processInfo.arguments.contains("--ui-testing")
        _environment = State(
            wrappedValue: AppEnvironment(
                loginItemService: SMAppServiceLoginItemService(),
                registrationStore: UserDefaultsAutomaticLoginItemRegistrationStore(),
                automaticallyRegisterLoginItem: !isUITestLaunch,
                automaticallyRegisterGlobalHotKey: !isUITestLaunch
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
                    environment.globalHotKeyService.stop()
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
