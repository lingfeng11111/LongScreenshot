import Carbon.HIToolbox
import Foundation

private final class NativeGlobalHotKeyCallbackBox {
    private let lock = NSLock()
    private var handlers: [UInt32: GlobalHotKeyHandler] = [:]

    func setHandler(_ handler: @escaping GlobalHotKeyHandler, for token: UInt32) {
        lock.lock()
        handlers[token] = handler
        lock.unlock()
    }

    func removeHandler(for token: UInt32) {
        lock.lock()
        handlers.removeValue(forKey: token)
        lock.unlock()
    }

    func invokeHandler(for token: UInt32) {
        lock.lock()
        let handler = handlers[token]
        lock.unlock()

        guard let handler else { return }
        Task { @MainActor in
            handler()
        }
    }
}

private enum NativeGlobalHotKeyError: LocalizedError {
    case installEventHandler(OSStatus)
    case registerHotKey(OSStatus)
    case unregisterHotKey(OSStatus)

    var errorDescription: String? {
        switch self {
        case let .installEventHandler(status):
            return "Could not install the global shortcut event handler (OSStatus \(status))."
        case let .registerHotKey(status):
            return "The shortcut is unavailable or conflicts with another shortcut (OSStatus \(status))."
        case let .unregisterHotKey(status):
            return "Could not release the previous global shortcut (OSStatus \(status))."
        }
    }
}

/// Registers only Carbon hotkeys. It does not install a key logger, event tap,
/// or NSEvent monitor, so it does not require Input Monitoring or Accessibility.
@MainActor
final class NativeGlobalHotKeyRegistrar: GlobalHotKeyRegistering {
    private static let signature: OSType = 0x4C53484B // "LSHK"

    private let callbackBox = NativeGlobalHotKeyCallbackBox()
    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var nextTokenValue: UInt32 = 1

    func register(
        _ hotKey: GlobalHotKey,
        handler: @escaping GlobalHotKeyHandler
    ) throws -> GlobalHotKeyRegistrationToken {
        let token = GlobalHotKeyRegistrationToken(rawValue: nextTokenValue)
        nextTokenValue = nextTokenValue == UInt32.max ? 1 : nextTokenValue + 1

        try installEventHandlerIfNeeded()

        var hotKeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotKey.keyCode,
            carbonModifiers(for: hotKey.modifiers),
            EventHotKeyID(signature: Self.signature, id: token.rawValue),
            GetApplicationEventTarget(),
            OptionBits(0),
            &hotKeyRef
        )

        guard status == noErr, let hotKeyRef else {
            if hotKeyRefs.isEmpty {
                removeEventHandlerIfNeeded()
            }
            throw NativeGlobalHotKeyError.registerHotKey(status)
        }

        hotKeyRefs[token.rawValue] = hotKeyRef
        callbackBox.setHandler(handler, for: token.rawValue)
        return token
    }

    func unregister(_ token: GlobalHotKeyRegistrationToken) throws {
        guard let hotKeyRef = hotKeyRefs[token.rawValue] else {
            return
        }

        let status = UnregisterEventHotKey(hotKeyRef)
        guard status == noErr else {
            throw NativeGlobalHotKeyError.unregisterHotKey(status)
        }

        hotKeyRefs.removeValue(forKey: token.rawValue)
        callbackBox.removeHandler(for: token.rawValue)

        if hotKeyRefs.isEmpty {
            removeEventHandlerIfNeeded()
        }
    }

    private func installEventHandlerIfNeeded() throws {
        guard eventHandlerRef == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        var handlerRef: EventHandlerRef?
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.eventHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(callbackBox).toOpaque(),
            &handlerRef
        )

        guard status == noErr, let handlerRef else {
            throw NativeGlobalHotKeyError.installEventHandler(status)
        }
        eventHandlerRef = handlerRef
    }

    private func removeEventHandlerIfNeeded() {
        guard let eventHandlerRef else { return }
        RemoveEventHandler(eventHandlerRef)
        self.eventHandlerRef = nil
    }

    private func carbonModifiers(for modifiers: GlobalHotKeyModifiers) -> UInt32 {
        var result: UInt32 = 0
        if modifiers.contains(.command) { result |= UInt32(cmdKey) }
        if modifiers.contains(.option) { result |= UInt32(optionKey) }
        if modifiers.contains(.control) { result |= UInt32(controlKey) }
        if modifiers.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }

    private static let eventHandler: EventHandlerUPP = { _, event, userData in
        guard let event, let userData else {
            return OSStatus(eventNotHandledErr)
        }

        var hotKeyID = EventHotKeyID(signature: 0, id: 0)
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr,
              hotKeyID.signature == NativeGlobalHotKeyRegistrar.signature else {
            return OSStatus(eventNotHandledErr)
        }

        let callbackBox = Unmanaged<NativeGlobalHotKeyCallbackBox>
            .fromOpaque(userData)
            .takeUnretainedValue()
        callbackBox.invokeHandler(for: hotKeyID.id)
        return noErr
    }

    deinit {
        for hotKeyRef in hotKeyRefs.values {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }
}
