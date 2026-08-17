import AppKit
import SwiftUI

extension GlobalHotKeyModifiers {
    init(eventFlags: NSEvent.ModifierFlags) {
        var rawValue: UInt32 = 0
        if eventFlags.contains(.command) { rawValue |= Self.command.rawValue }
        if eventFlags.contains(.option) { rawValue |= Self.option.rawValue }
        if eventFlags.contains(.control) { rawValue |= Self.control.rawValue }
        if eventFlags.contains(.shift) { rawValue |= Self.shift.rawValue }
        self.init(rawValue: rawValue)
    }
}

@MainActor
struct ShortcutRecorder: NSViewRepresentable {
    let isRecording: Bool
    let onShortcut: (GlobalHotKey) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> LocalShortcutRecorderView {
        LocalShortcutRecorderView(
            isRecording: isRecording,
            onShortcut: onShortcut,
            onCancel: onCancel
        )
    }

    func updateNSView(_ nsView: LocalShortcutRecorderView, context: Context) {
        nsView.isRecording = isRecording
        nsView.onShortcut = onShortcut
        nsView.onCancel = onCancel

        if isRecording {
            nsView.window?.makeFirstResponder(nsView)
        } else if nsView.window?.firstResponder === nsView {
            nsView.window?.makeFirstResponder(nil)
        }
    }
}

@MainActor
final class LocalShortcutRecorderView: NSView {
    var isRecording: Bool
    var onShortcut: (GlobalHotKey) -> Void
    var onCancel: () -> Void

    init(
        isRecording: Bool,
        onShortcut: @escaping (GlobalHotKey) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.isRecording = isRecording
        self.onShortcut = onShortcut
        self.onCancel = onCancel
        super.init(frame: .zero)
        setAccessibilityRole(.textField)
        setAccessibilityLabel("Shortcut recorder")
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if isRecording {
            window?.makeFirstResponder(self)
        }
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }

        if event.keyCode == 53 {
            onCancel()
            return
        }

        onShortcut(
            GlobalHotKey(
                keyCode: UInt32(event.keyCode),
                modifiers: GlobalHotKeyModifiers(eventFlags: event.modifierFlags)
            )
        )
    }
}
