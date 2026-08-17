import Foundation

@MainActor
protocol GlobalHotKeyStoring: AnyObject {
    func load() -> GlobalHotKey?
    func save(_ hotKey: GlobalHotKey)
}
