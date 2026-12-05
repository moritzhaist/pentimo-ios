import XCTest

/// The reference overlay: take a photo, then use it as reference.
final class OverlayTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLastPhotoBecomesReference() throws {
        let app = XCUIApplication.launchedForTesting()
        let shutter = app.buttons["shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))

        shutter.tap()
        // Saving the photo finishes asynchronously; the menu offers the photo once it is saved.
        let useLastPhoto = app.buttons["Use Last Photo"]
        for _ in 0..<5 where !useLastPhoto.exists {
            app.buttons["referenceMenu"].tap()
            if !useLastPhoto.waitForExistence(timeout: 1) {
                app.buttons["referenceMenu"].tap()
            }
        }
        useLastPhoto.tap()

        XCTAssertTrue(app.sliders["Reference Opacity"].waitForExistence(timeout: 5))
        // The simulated camera shows the same scene as the reference, so the guide reports a match.
        XCTAssertTrue(app.staticTexts["alignmentGuide"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "alignment-guide")
        let styleMenu = app.buttons["overlayStyle"]
        XCTAssertTrue(styleMenu.exists)
        attachScreenshot(of: app, named: "overlay-photo")
        styleMenu.tap()
        XCTAssertTrue(app.buttons["Outlines"].waitForExistence(timeout: 2))
        app.buttons["Outlines"].tap()
        sleep(2)
        attachScreenshot(of: app, named: "overlay-edges")

        styleMenu.tap()
        XCTAssertTrue(app.buttons["Wipe"].waitForExistence(timeout: 2))
        app.buttons["Wipe"].tap()
        XCTAssertTrue(app.otherElements["Wipe Divider"].waitForExistence(timeout: 2))
        attachScreenshot(of: app, named: "overlay-wipe")
    }
}

extension XCTestCase {
    /// Keeps a screenshot in the test result for visual review.
    @MainActor
    func attachScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
