struct AutomaticLoginItemRegistrationState: Equatable, Sendable {
    let automaticRegistrationAttempted: Bool
    let observedManagedLoginItemState: Bool
}

@MainActor
protocol AutomaticLoginItemRegistrationStoring: AnyObject {
    var state: AutomaticLoginItemRegistrationState { get }

    func markAutomaticRegistrationAttempted()
    func markManagedLoginItemStateObserved()
}
