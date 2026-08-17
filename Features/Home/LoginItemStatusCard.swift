import SwiftUI

struct LoginItemStatusCard: View {
    let state: LoginItemState
    let onOpenSettings: () -> Void

    var body: some View {
        let presentation = LoginItemStatusPresentation(state: state)

        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: presentation.systemImageName)
                        .foregroundStyle(presentation.tint)
                        .imageScale(.large)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(presentation.title)
                            .font(.headline)
                        Text(presentation.detail)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                if let error = state.lastErrorMessage {
                    Text("System detail: \(error)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                Button("Open Login Items Settings", action: onOpenSettings)
                    .accessibilityIdentifier("open-login-items-settings")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("Login item status", systemImage: "person.crop.circle.badge.checkmark")
                .accessibilityIdentifier("login-item-status")
        }
    }
}
