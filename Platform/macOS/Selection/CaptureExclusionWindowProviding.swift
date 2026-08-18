import Foundation

/// Platform-only identity for a transient feedback window. Core never sees
/// this value; a future screen-frame adapter can query it when excluding app
/// feedback windows from capture.
struct CaptureExclusionWindowDescriptor: Equatable, Sendable {
    let role: String
    let windowNumber: Int
    let displayID: UInt32
}

@MainActor
protocol CaptureExclusionWindowProviding: AnyObject {
    var captureExclusionWindowDescriptors: [CaptureExclusionWindowDescriptor] { get }
}
