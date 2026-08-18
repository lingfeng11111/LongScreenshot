import XCTest
@testable import LongScreenshot

final class ScreenRecordingAuthorizationPresentationTests: XCTestCase {
    func testNotRequestedPresentationOffersExplicitRequest() {
        let presentation = ScreenRecordingAuthorizationPresentation(
            state: .notRequested
        )

        XCTAssertEqual(presentation.title, "Screen Recording Access Needed")
        XCTAssertEqual(
            presentation.actionTitle,
            "Request Screen Recording Access"
        )
        XCTAssertTrue(presentation.detail.contains("does not record audio"))
    }

    func testDeniedPresentationExplainsManualSystemSettingsPath() {
        let presentation = ScreenRecordingAuthorizationPresentation(state: .denied)

        XCTAssertEqual(presentation.title, "Screen Recording Access Denied")
        XCTAssertNil(presentation.actionTitle)
        XCTAssertTrue(
            presentation.detail.contains(
                "System Settings > Privacy & Security > Screen & System Audio Recording"
            )
        )
    }

    func testRestartRequiredPresentationDoesNotClaimAccessIsReady() {
        let presentation = ScreenRecordingAuthorizationPresentation(
            state: .restartRequired
        )

        XCTAssertEqual(presentation.title, "Restart LongScreenshot to Continue")
        XCTAssertNil(presentation.actionTitle)
        XCTAssertTrue(presentation.detail.contains("Quit and reopen"))
    }

    func testAuthorizedPresentationIsReadyButDoesNotClaimCaptureImplemented() {
        let presentation = ScreenRecordingAuthorizationPresentation(
            state: .authorized
        )

        XCTAssertEqual(presentation.title, "Screen Recording Ready")
        XCTAssertNil(presentation.actionTitle)
        XCTAssertTrue(presentation.detail.contains("when capture is implemented"))
    }
}
