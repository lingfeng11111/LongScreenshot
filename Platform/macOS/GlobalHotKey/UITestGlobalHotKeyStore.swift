import Foundation

@MainActor
final class UITestGlobalHotKeyStore: GlobalHotKeyStoring {
    private var value: GlobalHotKey?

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
