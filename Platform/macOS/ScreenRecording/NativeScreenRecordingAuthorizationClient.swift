import CoreGraphics

@MainActor
final class NativeScreenRecordingAuthorizationClient: ScreenRecordingAuthorizationClient {
    func preflightAccess() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    func requestAccess() -> Bool {
        CGRequestScreenCaptureAccess()
    }
}
