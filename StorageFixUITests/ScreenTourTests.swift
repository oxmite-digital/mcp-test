import XCTest

/// Captures the main screens so layouts can be reviewed. No permission is granted.
final class ScreenTourTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testTour() { tour(prefix: "normal", extra: []) }

    func testTourWithLargeText() {
        tour(prefix: "largetext", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
    }

    private func tour(prefix: String, extra: [String]) {
        var app = XCUIApplication()
        app.launchArguments = ["-onboardingDone", "NO", "-stillMotion", "YES"] + extra
        app.launch()
        for (index, button) in ["Get started", "Continue", "Start diagnosis"].enumerated() {
            XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 30))
            assertOnScreen(app.buttons[button], in: app)
            shot("\(prefix)-0\(index + 1)-onboarding")
            if index < 2 { app.buttons[button].tap() }
        }
        app.terminate()

        app = XCUIApplication()
        app.launchArguments = ["-onboardingDone", "YES", "-stillMotion", "YES"] + extra
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 30))
        shot("\(prefix)-04-home")

        let primary = app.buttons.matching(NSPredicate(format: "label IN %@", ["Diagnose storage", "Continue my plan"])).firstMatch
        assertOnScreen(primary, in: app)
        XCTAssertLessThanOrEqual(primary.frame.maxY, app.tabBars.firstMatch.frame.minY, "Action is behind the tab bar")
        primary.tap()
        let concern = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "My iPhone is full")).firstMatch
        if concern.waitForExistence(timeout: 5) {
            concern.tap()
            shot("\(prefix)-05-concern")
            // The last choice must scroll clear of the pinned button.
            let last = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "I’m not sure")).firstMatch
            app.swipeUp()
            app.swipeUp()
            assertOnScreen(last, in: app)
            XCTAssertLessThanOrEqual(last.frame.maxY, app.buttons["Next"].frame.minY + 1, "Last choice is covered")
            assertOnScreen(app.buttons["Next"], in: app)
            app.buttons["Next"].tap()
            XCTAssertTrue(app.buttons["Skip and see my plan"].waitForExistence(timeout: 5))
            shot("\(prefix)-06-screenshot-input")
            app.buttons["Skip and see my plan"].tap()
        }
        let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Start guide: ")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        shot("\(prefix)-07-plan")
        start.tap()
        XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
        shot("\(prefix)-08-guide")
        assertOnScreen(app.buttons["Next"], in: app)
        assertOnScreen(app.buttons["I can’t find this setting"], in: app)
        XCTAssertGreaterThan(app.buttons["Next"].frame.minY, app.windows.firstMatch.frame.height * 0.45,
                             "Pinned actions take most of the screen")
        app.terminate()

        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Fixes"].waitForExistence(timeout: 30))
        app.tabBars.buttons["Fixes"].tap()
        shot("\(prefix)-09-fixes")
        app.buttons["WhatsApp"].firstMatch.tap()
        shot("\(prefix)-10-whatsapp")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Quick Clean"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Quick Clean"].waitForExistence(timeout: 5))
        shot("\(prefix)-11-quickclean")
        app.tabBars.buttons["Progress"].tap()
        shot("\(prefix)-12-progress")
    }

    private func assertOnScreen(_ element: XCUIElement, in app: XCUIApplication,
                                file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), file: file, line: line)
        XCTAssertTrue(element.isHittable, "\(element.label) is not tappable", file: file, line: line)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(element.frame), "\(element.label) is clipped",
                      file: file, line: line)
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
