import Foundation

typealias GlobalHotKeyHandler = @MainActor () -> Void

@MainActor
protocol GlobalHotKeyRegistering: AnyObject {
    func register(
        _ hotKey: GlobalHotKey,
        handler: @escaping GlobalHotKeyHandler
    ) throws -> GlobalHotKeyRegistrationToken

    func unregister(_ token: GlobalHotKeyRegistrationToken) throws
}
