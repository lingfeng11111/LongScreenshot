import SwiftUI

struct LoginItemStatusPresentation: Equatable {
    let title: String
    let detail: String
    let systemImageName: String
    let tint: Color

    init(state: LoginItemState) {
        switch state.status {
        case .enabled:
            title = "Enabled"
            detail = "macOS has registered LongScreenshot to open at login."
            systemImageName = "checkmark.shield.fill"
            tint = .green
        case .requiresApproval:
            title = "Needs approval"
            detail = "macOS is waiting for approval in System Settings."
            systemImageName = "exclamationmark.shield.fill"
            tint = .orange
        case .notRegistered:
            title = state.lastErrorMessage == nil ? "Not registered" : "Registration failed"
            detail = state.lastErrorMessage == nil
                ? "LongScreenshot remains available when launched manually."
                : "Automatic registration did not complete; manual launch remains available."
            systemImageName = "minus.shield"
            tint = .secondary
        case .notFound:
            title = "Unavailable"
            detail = "macOS did not find a valid app bundle for login registration."
            systemImageName = "questionmark.circle"
            tint = .secondary
        }
    }

    static func == (lhs: LoginItemStatusPresentation, rhs: LoginItemStatusPresentation) -> Bool {
        lhs.title == rhs.title
            && lhs.detail == rhs.detail
            && lhs.systemImageName == rhs.systemImageName
    }
}
