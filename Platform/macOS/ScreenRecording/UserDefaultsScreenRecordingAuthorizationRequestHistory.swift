import Foundation

@MainActor
final class UserDefaultsScreenRecordingAuthorizationRequestHistory:
    ScreenRecordingAuthorizationRequestHistoryStoring {
    static let requestStartedKey =
        "com.lingfeng.LongScreenshot.screenRecordingRequestStarted.v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var hasRequestedAccess: Bool {
        defaults.bool(forKey: Self.requestStartedKey)
    }

    func markRequestStarted() {
        defaults.set(true, forKey: Self.requestStartedKey)
    }
}
