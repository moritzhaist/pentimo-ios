import XCTest

/// The onboarding on first launch.
final class OnboardingTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testContinueThroughOnboardingOpensCamera() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-showOnboarding"]
        app.launch()

        let next = app.buttons["onboardingNext"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "onboarding-1")
        next.tap()
        attachScreenshot(of: app, named: "onboarding-2")
        next.tap()
        next.tap()

        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSkipOpensCamera() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-showOnboarding"]
        app.launch()

        let skip = app.buttons["skipOnboarding"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        skip.tap()

        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout: 5))
    }
}
