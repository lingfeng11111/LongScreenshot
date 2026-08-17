import SwiftUI

struct AppStatusCard: View {
    let status: AppRuntimeStatus

    var body: some View {
        GroupBox {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .imageScale(.large)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Running")
                        .font(.headline)
                    Text(detailText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .accessibilityElement(children: .combine)
        } label: {
            Label("App status", systemImage: "app.badge")
                .accessibilityIdentifier("app-status")
        }
    }

    private var detailText: String {
        switch status {
        case .running:
            return "LongScreenshot is active and will keep running after this window closes."
        }
    }
}
