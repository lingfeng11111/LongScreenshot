import AppKit

@MainActor
protocol DisplaySnapshotProviding: AnyObject {
    func snapshots() throws -> [DisplaySnapshot]
}

enum NSScreenSnapshotProviderError: LocalizedError {
    case noScreens
    case missingDisplayID(index: Int)
    case invalidScale(index: Int)

    var errorDescription: String? {
        switch self {
        case .noScreens:
            return "macOS reported no display for the selection overlay."
        case let .missingDisplayID(index):
            return "Display metadata was unavailable for screen \(index)."
        case let .invalidScale(index):
            return "Display scale was invalid for screen \(index)."
        }
    }
}

@MainActor
final class NSScreenSnapshotProvider: DisplaySnapshotProviding {
    func snapshots() throws -> [DisplaySnapshot] {
        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            throw NSScreenSnapshotProviderError.noScreens
        }

        // Map, rather than compactMap, so one malformed screen fails the
        // presentation instead of silently creating fewer panels than screens.
        return try screens.enumerated().map { index, screen in
            let displayNumber = screen.deviceDescription[
                NSDeviceDescriptionKey("NSScreenNumber")
            ] as? NSNumber
            guard let displayNumber else {
                throw NSScreenSnapshotProviderError.missingDisplayID(index: index)
            }

            let scale = Double(screen.backingScaleFactor)
            guard scale > 0 else {
                throw NSScreenSnapshotProviderError.invalidScale(index: index)
            }

            let colorSpaceIdentifierOrLabel: String
            if let cgName = screen.colorSpace?.cgColorSpace?.name {
                colorSpaceIdentifierOrLabel = cgName as String
            } else if let colorSpace = screen.colorSpace {
                colorSpaceIdentifierOrLabel =
                    "nscolorspace-model-\(colorSpace.colorSpaceModel.rawValue)"
            } else {
                colorSpaceIdentifierOrLabel = "unknown"
            }

            return DisplaySnapshot(
                displayID: displayNumber.uint32Value,
                globalFrame: screen.frame,
                scale: scale,
                pointSize: screen.frame.size,
                colorSpaceIdentifierOrLabel: colorSpaceIdentifierOrLabel
            )
        }
    }
}
