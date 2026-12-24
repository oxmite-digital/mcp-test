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
        app.launchArguments = ["-onboardingDone", "NO"] + extra
        app.launch()
        for (index, button) in ["Get started", "Continue", "Start diagnosis"].enumerated() {
            XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 30))
            shot("\(prefix)-0\(index + 1)-onboarding")
            if index < 2 { app.buttons[button].tap() }
        }
        app.terminate()

        app = XCUIApplication()
        app.launchArguments = ["-onboardingDone", "YES"] + extra
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 30))
        shot("\(prefix)-04-home")

        app.buttons.matching(NSPredicate(format: "label IN %@", ["Diagnose storage", "Continue my plan"])).firstMatch.tap()
        let concern = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "My iPhone is full")).firstMatch
        if concern.waitForExistence(timeout: 5) {
            concern.tap()
            shot("\(prefix)-05-concern")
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

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
