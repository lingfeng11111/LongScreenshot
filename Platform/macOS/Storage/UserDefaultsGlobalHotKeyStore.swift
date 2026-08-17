import Foundation

@MainActor
final class UserDefaultsGlobalHotKeyStore: GlobalHotKeyStoring {
    private static let key = "com.lingfeng.LongScreenshot.globalHotKey.v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> GlobalHotKey? {
        guard let data = defaults.data(forKey: Self.key) else {
            return nil
        }

        guard let hotKey = try? JSONDecoder().decode(GlobalHotKey.self, from: data), hotKey.isValid else {
            return nil
        }
        return hotKey
    }

    func save(_ hotKey: GlobalHotKey) {
        guard hotKey.isValid else { return }
        guard let data = try? JSONEncoder().encode(hotKey) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
