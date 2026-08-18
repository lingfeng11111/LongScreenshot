import XCTest
@testable import LongScreenshot

final class LongScreenshotLaunchModeTests: XCTestCase {
    func testNormalLaunchEnablesBothRegistrations() {
        let mode = LongScreenshotLaunchMode(arguments: ["LongScreenshot"])

        XCTAssertEqual(mode, .normal)
        XCTAssertFalse(mode.isUITestLaunch)
        XCTAssertTrue(mode.automaticallyRegisterLoginItem)
        XCTAssertTrue(mode.automaticallyRegisterGlobalHotKey)
    }

    func testRegularUITestDisablesRealRegistrations() {
        let mode = LongScreenshotLaunchMode(
            arguments: ["LongScreenshot", "--ui-testing"]
        )

        XCTAssertEqual(mode, .uiTesting)
        XCTAssertTrue(mode.isUITestLaunch)
        XCTAssertFalse(mode.automaticallyRegisterLoginItem)
        XCTAssertFalse(mode.automaticallyRegisterGlobalHotKey)
    }

    func testGlobalHotKeyUITestKeepsTestIsolationButEnablesCarbonPath() {
        let mode = LongScreenshotLaunchMode(
            arguments: [
                "LongScreenshot",
                "--ui-testing",
                "--ui-testing-global-hotkey"
            ]
        )

        XCTAssertEqual(mode, .uiTestingGlobalHotKey)
        XCTAssertTrue(mode.isUITestLaunch)
        XCTAssertFalse(mode.automaticallyRegisterLoginItem)
        XCTAssertTrue(mode.automaticallyRegisterGlobalHotKey)
    }

    func testGlobalHotKeyFlagWithoutUITestFlagDoesNotChangeNormalLaunchPolicy() {
        let mode = LongScreenshotLaunchMode(
            arguments: ["LongScreenshot", "--ui-testing-global-hotkey"]
        )

        XCTAssertEqual(mode, .normal)
        XCTAssertFalse(mode.isUITestLaunch)
        XCTAssertTrue(mode.automaticallyRegisterLoginItem)
        XCTAssertTrue(mode.automaticallyRegisterGlobalHotKey)
    }
}
