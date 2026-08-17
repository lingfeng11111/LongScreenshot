import XCTest
@testable import LongScreenshot

final class LoginItemRegistrationPolicyTests: XCTestCase {
    func testUnregisteredItemIsRegisteredOnFirstNormalLaunch() {
        XCTAssertEqual(
            LoginItemRegistrationPolicy.decision(
                for: .notRegistered,
                hasAttemptedRegistration: false,
                hasObservedManagedLoginItemState: false
            ),
            .register
        )
    }

    func testUnregisteredItemIsNotRetriedAfterAnAttempt() {
        XCTAssertEqual(
            LoginItemRegistrationPolicy.decision(
                for: .notRegistered,
                hasAttemptedRegistration: true,
                hasObservedManagedLoginItemState: false
            ),
            .noAction
        )
    }

    func testEnabledAndApprovalStatesDoNotTriggerARegistrationLoop() {
        XCTAssertEqual(
            LoginItemRegistrationPolicy.decision(
                for: .enabled,
                hasAttemptedRegistration: false,
                hasObservedManagedLoginItemState: false
            ),
            .noAction
        )
        XCTAssertEqual(
            LoginItemRegistrationPolicy.decision(
                for: .requiresApproval,
                hasAttemptedRegistration: false,
                hasObservedManagedLoginItemState: false
            ),
            .noAction
        )
        XCTAssertEqual(
            LoginItemRegistrationPolicy.decision(
                for: .notFound,
                hasAttemptedRegistration: false,
                hasObservedManagedLoginItemState: false
            ),
            .noAction
        )
    }

    func testObservedManagedStatePreventsRegistrationAfterTheItemIsDisabled() {
        XCTAssertEqual(
            LoginItemRegistrationPolicy.decision(
                for: .notRegistered,
                hasAttemptedRegistration: false,
                hasObservedManagedLoginItemState: true
            ),
            .noAction
        )
    }
}
