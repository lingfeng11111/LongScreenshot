import Foundation

struct GlobalHotKeyModifiers: OptionSet, Codable, Hashable, Sendable {
    let rawValue: UInt32

    static let command = Self(rawValue: 1 << 0)
    static let option = Self(rawValue: 1 << 1)
    static let control = Self(rawValue: 1 << 2)
    static let shift = Self(rawValue: 1 << 3)

    private static let supportedMask: UInt32 = [
        command,
        option,
        control,
        shift
    ].reduce(0) { $0 | $1.rawValue }

    init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(rawValue: try container.decode(UInt32.self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    var isValid: Bool {
        rawValue != 0
            && (rawValue & ~Self.supportedMask) == 0
            && (contains(.command) || contains(.option) || contains(.control))
    }

    var displaySymbols: String {
        var symbols = ""
        if contains(.control) { symbols += "⌃" }
        if contains(.option) { symbols += "⌥" }
        if contains(.shift) { symbols += "⇧" }
        if contains(.command) { symbols += "⌘" }
        return symbols
    }
}

struct GlobalHotKey: Codable, Equatable, Hashable, Sendable {
    static let defaultShortcut = GlobalHotKey(
        keyCode: 19,
        modifiers: [.shift, .command]
    )

    let keyCode: UInt32
    let modifiers: GlobalHotKeyModifiers

    var isValid: Bool {
        hasSupportedKeyCode && modifiers.isValid
    }

    var displayValue: String {
        "\(modifiers.displaySymbols)\(keyDisplayValue ?? "Unsupported")"
    }

    private var keyDisplayValue: String? {
        switch keyCode {
        case 18:
            return "1"
        case 19:
            return "2"
        case 20:
            return "3"
        case 21:
            return "4"
        case 23:
            return "5"
        case 22:
            return "6"
        case 26:
            return "7"
        case 28:
            return "8"
        case 25:
            return "9"
        case 29:
            return "0"
        default:
            return nil
        }
    }

    private var hasSupportedKeyCode: Bool {
        keyDisplayValue != nil
    }
}

struct GlobalHotKeyRegistrationToken: Equatable, Hashable, Sendable {
    let rawValue: UInt32
}

enum GlobalHotKeyError: Error, Equatable, Sendable, LocalizedError {
    case invalidShortcut
    case registrationFailed(String)
    case unregistrationFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidShortcut:
            return "The shortcut must contain Command, Option, or Control and a supported number key."
        case let .registrationFailed(message), let .unregistrationFailed(message):
            return message
        }
    }
}
