import Foundation

enum LongScreenshotLaunchMode: Equatable, Sendable {
    case normal
    case uiTesting
    case uiTestingGlobalHotKey

    init(arguments: [String]) {
        let isUITesting = arguments.contains("--ui-testing")
        let isGlobalHotKeyUITesting = arguments.contains("--ui-testing-global-hotkey")

        if isUITesting && isGlobalHotKeyUITesting {
            self = .uiTestingGlobalHotKey
        } else if isUITesting {
            self = .uiTesting
        } else {
            self = .normal
        }
    }

    var isUITestLaunch: Bool {
        self != .normal
    }

    var automaticallyRegisterLoginItem: Bool {
        self == .normal
    }

    var automaticallyRegisterGlobalHotKey: Bool {
        self == .normal || self == .uiTestingGlobalHotKey
    }
}
