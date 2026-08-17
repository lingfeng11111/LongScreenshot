import SwiftUI

struct CaptureStatusCard: View {
    let service: GlobalHotKeyService

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 7) {
                Text(readinessTitle)
                    .font(.headline)
                    .accessibilityIdentifier("capture-readiness")
                Text(readinessDetail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("Capture status", systemImage: "rectangle.dashed.badge.record")
            .accessibilityIdentifier("capture-status")
        }
    }

    private var readinessTitle: String {
        switch service.triggerState {
        case .idle:
            return service.registrationState == .registered
                ? "Ready for the next selection step"
                : "Waiting for shortcut registration"
        case .hotKeyTriggeredWaitingForSelection:
            return "Shortcut triggered; selection is next"
        }
    }

    private var readinessDetail: String {
        switch service.triggerState {
        case .idle:
            return service.shortcutStatusDetail
        case .hotKeyTriggeredWaitingForSelection:
            return "The event was received. Screen selection will be implemented in the next slice."
        }
    }
}
