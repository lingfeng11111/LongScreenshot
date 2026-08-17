import Foundation

@MainActor
final class UserDefaultsAutomaticLoginItemRegistrationStore: AutomaticLoginItemRegistrationStoring {
    private enum Key {
        static let automaticRegistrationAttempted =
            "com.lingfeng.LongScreenshot.loginItem.automaticRegistrationAttempted"
        static let observedManagedLoginItemState =
            "com.lingfeng.LongScreenshot.loginItem.observedManagedLoginItemState"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var state: AutomaticLoginItemRegistrationState {
        AutomaticLoginItemRegistrationState(
            automaticRegistrationAttempted: defaults.bool(forKey: Key.automaticRegistrationAttempted),
            observedManagedLoginItemState: defaults.bool(forKey: Key.observedManagedLoginItemState)
        )
    }

    func markAutomaticRegistrationAttempted() {
        defaults.set(true, forKey: Key.automaticRegistrationAttempted)
    }

    func markManagedLoginItemStateObserved() {
        defaults.set(true, forKey: Key.observedManagedLoginItemState)
    }
}
