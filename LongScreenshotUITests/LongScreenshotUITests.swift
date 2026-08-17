import XCTest

final class LongScreenshotUITests: XCTestCase {
    func testPhaseOneHomeShowsFoundationElements() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()

        XCTAssertTrue(app.staticTexts["app-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["shortcut-key"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["capture-readiness"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["restore-default-shortcut"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["open-login-items-settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["quit-button"].waitForExistence(timeout: 5))
    }

    func testFocusedShortcutRecorderAcceptsLocalCombination() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()

        let shortcutKey = app.staticTexts["shortcut-key"]
        XCTAssertTrue(shortcutKey.waitForExistence(timeout: 5))
        app.buttons["record-shortcut"].click()

        app.typeKey("3", modifierFlags: [.command])

        XCTAssertEqual(shortcutKey.value as? String, "⌘3")
    }
}
