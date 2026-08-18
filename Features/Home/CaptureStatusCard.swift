import SwiftUI

struct CaptureStatusCard: View {
    let service: GlobalHotKeyService
    let selectionService: SelectionService

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 7) {
                Text(readinessTitle)
                    .font(.headline)
                    .accessibilityIdentifier("capture-readiness")
                Text(readinessDetail)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                if case .selectionReadyWaitingForScroll = selectionService.state {
                    Button("Cancel waiting for scroll") {
                        selectionService.cancelSelection()
                    }
                    .accessibilityIdentifier("cancel-waiting-for-scroll")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("Capture status", systemImage: "rectangle.dashed.badge.record")
            .accessibilityIdentifier("capture-status")
        }
    }

    private var readinessTitle: String {
        switch selectionService.state {
        case .selecting:
            return "Select one display region"
        case .selectionReadyWaitingForScroll:
            return "Selection received; waiting for scroll"
        case .idle:
            if selectionService.lastPresentationErrorMessage != nil {
                return "Capture preparation unavailable"
            }

            switch service.triggerState {
            case .idle:
                return service.registrationState == .registered
                    ? "Ready for the next selection step"
                    : "Waiting for shortcut registration"
            case .hotKeyTriggeredWaitingForSelection:
                return "Shortcut triggered; selection could not start"
            }
        }
    }

    private var readinessDetail: String {
        switch selectionService.state {
        case .selecting:
            return selectionService.lastTooSmallMessage
                ?? "Drag within one display. Press Esc to cancel."
        case let .selectionReadyWaitingForScroll(result):
            return "Display \(result.displayID), \(Int(result.localPointRect.width))×\(Int(result.localPointRect.height)) points at \(result.scale)x. Scroll to start; capture has not started."
        case .idle:
            if let presentationError = selectionService.lastPresentationErrorMessage {
                return presentationError
            }

            switch service.triggerState {
            case .idle:
                return service.shortcutStatusDetail
            case .hotKeyTriggeredWaitingForSelection:
                return "The global shortcut was received, but the display overlay could not be started."
            }
        }
    }
}
