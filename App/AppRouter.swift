import AppKit

@MainActor
final class AppRouter {
    private var openHomeWindowAction: (() -> Void)?

    weak var homeWindow: NSWindow?

    func registerHomeWindow(_ window: NSWindow?) {
        homeWindow = window
    }

    func installOpenHomeWindowAction(_ action: @escaping () -> Void) {
        openHomeWindowAction = action
    }

    func showHome() {
        if let homeWindow {
            if homeWindow.isMiniaturized {
                homeWindow.deminiaturize(nil)
            }
            homeWindow.makeKeyAndOrderFront(nil)
        } else {
            openHomeWindowAction?()
        }

        NSApp.activate(ignoringOtherApps: true)
    }

    func terminate() {
        NSApp.terminate(nil)
    }
}
