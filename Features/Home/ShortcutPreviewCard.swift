import SwiftUI

struct ShortcutPreviewCard: View {
    let service: GlobalHotKeyService

    @State private var isRecording = false

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 16) {
                    Text(service.shortcut.displayValue)
                        .font(.system(.title2, design: .monospaced).weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityIdentifier("shortcut-key")

                    VStack(alignment: .leading, spacing: 5) {
                        Text(service.shortcutStatusTitle)
                            .font(.headline)
                        Text("Press this global hotkey to select one display. A successful selection only marks the next wait-for-scroll boundary.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }

                HStack {
                    Button(isRecording ? "Cancel" : "Change shortcut") {
                        isRecording.toggle()
                    }
                    .accessibilityIdentifier("record-shortcut")

                    Button("Restore default") {
                        service.restoreDefaultShortcut()
                    }
                    .accessibilityIdentifier("restore-default-shortcut")
                }

                if isRecording {
                    Text("Press a supported number key with Command, Option, or Control. Shift is optional; Esc cancels recording.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ShortcutRecorder(
                        isRecording: true,
                        onShortcut: { candidate in
                            if service.updateShortcut(candidate) {
                                isRecording = false
                            }
                        },
                        onCancel: {
                            isRecording = false
                        }
                    )
                    .frame(width: 1, height: 1)
                    .accessibilityIdentifier("shortcut-recorder")
                }

                if service.registrationState == .failed,
                   let errorMessage = service.lastErrorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("shortcut-error")
                }
            }
        } label: {
            Label("Shortcut", systemImage: "keyboard")
                .accessibilityIdentifier("shortcut-preview")
        }
    }
}
