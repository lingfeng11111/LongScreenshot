import SwiftUI

struct ScreenRecordingAuthorizationCard: View {
    let service: ScreenRecordingAuthorizationService

    var body: some View {
        let presentation = ScreenRecordingAuthorizationPresentation(state: service.state)

        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: presentation.systemImageName)
                        .foregroundStyle(tint)
                        .imageScale(.large)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(presentation.title)
                            .font(.headline)
                            .accessibilityIdentifier("screen-recording-title")
                        Text(presentation.detail)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("screen-recording-detail")
                    }
                }

                if let actionTitle = presentation.actionTitle {
                    Button(actionTitle) {
                        service.requestAccess()
                    }
                    .accessibilityIdentifier("request-screen-recording-access")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("Screen recording permission", systemImage: "display.2")
                .accessibilityIdentifier("screen-recording-status")
        }
    }

    private var tint: Color {
        switch service.state {
        case .notRequested:
            return .orange
        case .denied:
            return .red
        case .restartRequired:
            return .orange
        case .authorized:
            return .green
        }
    }
}
