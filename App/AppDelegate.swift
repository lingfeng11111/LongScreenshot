import AppKit
import OSLog

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let router = AppRouter()

    private var terminationHandler: (() -> Void)?

    private let logger = Logger(
        subsystem: "com.lingfeng.LongScreenshot",
        category: "lifecycle"
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        logger.info("LongScreenshot launched with accessory activation policy")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.router.showHome()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        logger.info("Reopen request received from the system")
        router.showHome()
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    func installTerminationHandler(_ handler: @escaping () -> Void) {
        terminationHandler = handler
    }

    func applicationWillTerminate(_ notification: Notification) {
        terminationHandler?()
    }

    func terminate() {
        logger.info("User requested application termination")
        router.terminate()
    }
}
