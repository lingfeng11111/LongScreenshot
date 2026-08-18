import XCTest

final class LongScreenshotUITests: XCTestCase {
    func testPhaseOneHomeShowsFoundationElements() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        app.activate()

        XCTAssertTrue(app.staticTexts["app-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["shortcut-key"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["capture-readiness"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["screen-recording-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["request-screen-recording-access"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["restore-default-shortcut"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["open-login-items-settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["quit-button"].waitForExistence(timeout: 5))
    }

    func testScreenRecordingDeniedHookShowsManualSettingsPath() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-screen-recording-denied"]
        app.launch()
        app.activate()

        XCTAssertTrue(app.staticTexts["screen-recording-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(
            app.staticTexts["screen-recording-title"].value as? String,
            "Screen Recording Access Denied"
        )
        XCTAssertTrue(
            (app.staticTexts["screen-recording-detail"].value as? String)?.contains(
                "System Settings > Privacy & Security > Screen & System Audio Recording"
            ) == true
        )
        XCTAssertFalse(app.buttons["request-screen-recording-access"].exists)
    }

    func testScreenRecordingRequestButtonUsesFakeAndShowsDenied() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        app.activate()

        let request = app.buttons["request-screen-recording-access"]
        XCTAssertTrue(request.waitForExistence(timeout: 5))
        request.click()

        let title = app.staticTexts["screen-recording-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Screen Recording Access Denied")
        XCTAssertFalse(request.exists)
    }

    func testScreenRecordingRestartRequiredHookExplainsReopen() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-screen-recording-restart-required"]
        app.launch()
        app.activate()

        XCTAssertTrue(app.staticTexts["screen-recording-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(
            app.staticTexts["screen-recording-title"].value as? String,
            "Restart LongScreenshot to Continue"
        )
        XCTAssertTrue(
            (app.staticTexts["screen-recording-detail"].value as? String)?.contains(
                "Quit and reopen"
            ) == true
        )
        XCTAssertFalse(app.buttons["request-screen-recording-access"].exists)
    }

    func testScreenRecordingAuthorizedHookShowsReadyWithoutCaptureClaim() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-screen-recording-authorized"]
        app.launch()
        app.activate()

        XCTAssertTrue(app.staticTexts["screen-recording-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(
            app.staticTexts["screen-recording-title"].value as? String,
            "Screen Recording Ready"
        )
        XCTAssertTrue(
            (app.staticTexts["screen-recording-detail"].value as? String)?.contains(
                "when capture is implemented"
            ) == true
        )
        XCTAssertFalse(app.buttons["request-screen-recording-access"].exists)
    }

    func testFocusedShortcutRecorderAcceptsLocalCombination() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        app.activate()

        let shortcutKey = app.staticTexts["shortcut-key"]
        XCTAssertTrue(shortcutKey.waitForExistence(timeout: 5))
        app.buttons["record-shortcut"].click()

        app.typeKey("3", modifierFlags: [.command])

        XCTAssertEqual(shortcutKey.value as? String, "⌘3")
    }

    func testUITestGlobalHotKeyLaunchReceivesShortcutFromFinder() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-global-hotkey"]
        app.launch()
        app.activate()

        let finder = XCUIApplication(bundleIdentifier: "com.apple.finder")
        finder.activate()
        finder.typeKey("2", modifierFlags: [.command, .shift])

        let overlay = firstSelectionOverlay(in: app)
        XCTAssertTrue(overlay.waitForExistence(timeout: 3))
        XCTAssertTrue(overlay.identifier.hasPrefix("selection-overlay-display-"))

        app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
        XCTAssertFalse(overlay.waitForExistence(timeout: 3))
    }

    func testNativeSelectionOverlayEscCancelsAndClosesItsPanel() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        app.activate()

        let begin = app.buttons["begin-selection-test"]
        XCTAssertTrue(begin.waitForExistence(timeout: 5))
        begin.click()

        let overlay = firstSelectionOverlay(in: app)
        XCTAssertTrue(overlay.waitForExistence(timeout: 3))
        XCTAssertTrue(overlay.identifier.hasPrefix("selection-overlay-display-"))

        app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])

        XCTAssertFalse(overlay.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["capture-readiness"].waitForExistence(timeout: 3))
    }

    func testNativeSelectionOverlayAcceptsOneRealDragAndCloses() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        app.activate()

        let begin = app.buttons["begin-selection-test"]
        XCTAssertTrue(begin.waitForExistence(timeout: 5))
        begin.click()

        let overlay = firstSelectionOverlay(in: app)
        XCTAssertTrue(overlay.waitForExistence(timeout: 3))
        XCTAssertTrue(overlay.identifier.hasPrefix("selection-overlay-display-"))

        let start = overlay.coordinate(
            withNormalizedOffset: CGVector(dx: 0.15, dy: 0.20)
        )
        let end = overlay.coordinate(
            withNormalizedOffset: CGVector(dx: 0.55, dy: 0.60)
        )
        start.press(forDuration: 0.1, thenDragTo: end)

        XCTAssertFalse(overlay.waitForExistence(timeout: 3))
        let readiness = app.staticTexts["capture-readiness"]
        XCTAssertTrue(readiness.waitForExistence(timeout: 3))
        XCTAssertTrue((readiness.value as? String)?.contains("Selection received") == true)

        let waitingFeedback = firstWaitingForScrollFeedback(in: app)
        XCTAssertTrue(waitingFeedback.waitForExistence(timeout: 3))
        XCTAssertTrue(waitingFeedback.identifier.hasPrefix("waiting-for-scroll-display-"))

        let cancelWaiting = app.buttons["cancel-waiting-for-scroll"]
        XCTAssertTrue(cancelWaiting.waitForExistence(timeout: 3))
        cancelWaiting.click()
        XCTAssertFalse(waitingFeedback.waitForExistence(timeout: 3))
    }

    func testSelectionResultHookPublishesStateWithoutGlobalRegistration() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-selection-result"]
        app.launch()
        app.activate()

        let begin = app.buttons["begin-selection-test"]
        let complete = app.buttons["complete-selection-test"]
        let cancelWaiting = app.buttons["cancel-waiting-for-scroll"]
        XCTAssertTrue(begin.waitForExistence(timeout: 5))
        XCTAssertTrue(complete.waitForExistence(timeout: 5))

        begin.click()
        complete.click()

        let readiness = app.staticTexts["capture-readiness"]
        XCTAssertTrue(readiness.waitForExistence(timeout: 3))
        XCTAssertTrue((readiness.value as? String)?.contains("Selection received") == true)

        XCTAssertTrue(cancelWaiting.waitForExistence(timeout: 3))
        cancelWaiting.click()
        XCTAssertFalse((readiness.value as? String)?.contains("Selection received") == true)
    }

    private func firstSelectionOverlay(in app: XCUIApplication) -> XCUIElement {
        let predicate = NSPredicate(
            format: "identifier BEGINSWITH %@",
            "selection-overlay-display-"
        )
        return app.descendants(matching: .any)
            .matching(predicate)
            .firstMatch
    }

    private func firstWaitingForScrollFeedback(in app: XCUIApplication) -> XCUIElement {
        let predicate = NSPredicate(
            format: "identifier BEGINSWITH %@",
            "waiting-for-scroll-display-"
        )
        return app.descendants(matching: .any)
            .matching(predicate)
            .firstMatch
    }
}
