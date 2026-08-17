import Foundation

enum LoginItemStatus: Equatable, Sendable {
    case enabled
    case requiresApproval
    case notRegistered
    case notFound
}

struct LoginItemState: Equatable, Sendable {
    let status: LoginItemStatus
    let lastErrorMessage: String?

    init(status: LoginItemStatus, lastErrorMessage: String? = nil) {
        self.status = status
        self.lastErrorMessage = lastErrorMessage
    }
}

enum LoginItemRegistrationDecision: Equatable, Sendable {
    case register
    case noAction
}

enum LoginItemRegistrationPolicy {
    static func decision(
        for status: LoginItemStatus,
        hasAttemptedRegistration: Bool,
        hasObservedManagedLoginItemState: Bool
    ) -> LoginItemRegistrationDecision {
        guard
            status == .notRegistered,
            !hasAttemptedRegistration,
            !hasObservedManagedLoginItemState
        else {
            return .noAction
        }

        return .register
    }
}
