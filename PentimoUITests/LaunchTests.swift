import XCTest

/// Smoke tests of the core flow, run against in-memory services (no real photos are touched).
final class LaunchTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAppLaunchesIntoCamera() throws {
        let app = XCUIApplication.launchedForTesting()

        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout: 5))
    }
}

extension XCUIApplication {
    /// Launches the app with in-memory services and without onboarding.
    @MainActor
    static func launchedForTesting() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        return app
    }
}
