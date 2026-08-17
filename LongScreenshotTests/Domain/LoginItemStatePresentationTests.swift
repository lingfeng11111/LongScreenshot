import XCTest
@testable import LongScreenshot

final class LoginItemStatePresentationTests: XCTestCase {
    func testStatusPresentationMapsEachSystemStateToVisibleText() {
        let enabled = LoginItemStatusPresentation(state: LoginItemState(status: .enabled))
        XCTAssertEqual(enabled.title, "Enabled")

        let approval = LoginItemStatusPresentation(state: LoginItemState(status: .requiresApproval))
        XCTAssertEqual(approval.title, "Needs approval")

        let notRegistered = LoginItemStatusPresentation(state: LoginItemState(status: .notRegistered))
        XCTAssertEqual(notRegistered.title, "Not registered")

        let unavailable = LoginItemStatusPresentation(state: LoginItemState(status: .notFound))
        XCTAssertEqual(unavailable.title, "Unavailable")
    }

    func testRegistrationFailureHasAVisibleFailureState() {
        let state = LoginItemState(
            status: .notRegistered,
            lastErrorMessage: "The service rejected the request."
        )

        let presentation = LoginItemStatusPresentation(state: state)

        XCTAssertEqual(presentation.title, "Registration failed")
        XCTAssertTrue(presentation.detail.contains("manual launch"))
    }
}
