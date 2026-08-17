import Foundation

@MainActor
protocol LoginItemServicing: AnyObject {
    func currentStatus() -> LoginItemStatus
    func register() throws
    func openLoginItemsSettings() -> Bool
}
