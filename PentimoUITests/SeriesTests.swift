import XCTest

/// The series flow: take photos, add them to a series, browse and compare.
final class SeriesTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCreateSeriesAndContinueIt() throws {
        let app = XCUIApplication.launchedForTesting()
        let shutter = app.buttons["shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))

        // First photo: new series.
        shutter.tap()
        XCTAssertTrue(app.buttons["addToSeries"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "review")
        app.buttons["addToSeries"].tap()
        let nameField = app.textFields["newSeriesName"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Garden\n")

        // Second photo goes straight into the active series.
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))
        shutter.tap()
        XCTAssertTrue(app.buttons["addToActiveSeries"].waitForExistence(timeout: 5))
        app.buttons["addToActiveSeries"].tap()

        // Browse the series.
        app.buttons["Series"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Garden,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "series-list")
        row.tap()
        XCTAssertTrue(app.buttons["newPhotoInSeries"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "series-detail")

        // Next photo from the series: its last photo becomes the reference.
        app.buttons["newPhotoInSeries"].tap()
        XCTAssertTrue(app.sliders["Reference Opacity"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "series-continue")
    }
}
