import XCTest

/// Launches the real app and walks the main routes without granting any permission.
final class SmokeTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testOnboardingIsThreeScreensAndTabsWork() {
        let app = XCUIApplication()
        app.launchArguments = ["-onboardingDone", "NO", "-stillMotion", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 20))
        app.buttons["Get started"].tap()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.buttons["Start diagnosis"].waitForExistence(timeout: 5))
    }

    func testSkipToHomeThenGuidanceWithoutPermissions() {
        let app = XCUIApplication()
        app.launchArguments = ["-onboardingDone", "YES", "-stillMotion", "YES"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Fixes"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Progress"].tap()
        XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Fixes"].tap()
        app.buttons["WhatsApp"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["WhatsApp"].waitForExistence(timeout: 5))
    }
}
