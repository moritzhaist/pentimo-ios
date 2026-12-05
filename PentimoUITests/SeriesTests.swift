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
        app.buttons["openSeries"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Garden,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "series-list")
        row.tap()
        XCTAssertTrue(app.buttons["newPhotoInSeries"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "series-detail")

        // Open a photo, show its info and swipe to the other photo.
        app.buttons.matching(identifier: "seriesPhoto").firstMatch.tap()
        let infoButton = app.buttons["photoInfoButton"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 5))
        infoButton.tap()
        XCTAssertTrue(app.otherElements["photoInfo"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "photo-info")
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["2 of 2"].waitForExistence(timeout: 5))
        app.buttons["closePhotoViewer"].tap()

        // Next photo from the series: its last photo becomes the reference.
        app.buttons["newPhotoInSeries"].tap()
        XCTAssertTrue(app.sliders["Reference Opacity"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "series-continue")
    }

    @MainActor
    func testAddLastPhotoToSeriesLater() throws {
        let app = XCUIApplication.launchedForTesting()
        let shutter = app.buttons["shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))

        shutter.tap()
        XCTAssertTrue(app.buttons["saveOnly"].waitForExistence(timeout: 5))
        app.buttons["saveOnly"].tap()

        // The thumbnail opens the photo just taken.
        let lastPhoto = app.buttons["lastPhoto"]
        XCTAssertTrue(lastPhoto.waitForExistence(timeout: 5))
        let enabled = NSPredicate(format: "isEnabled == true")
        expectation(for: enabled, evaluatedWith: lastPhoto)
        waitForExpectations(timeout: 5)
        lastPhoto.tap()
        let addToSeries = app.buttons["addRecentToSeries"]
        XCTAssertTrue(addToSeries.waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "recent-photo")

        addToSeries.tap()
        let nameField = app.textFields["newSeriesName"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Bridge\n")

        let inSeries = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Bridge")).firstMatch
        XCTAssertTrue(inSeries.waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "recent-photo-in-series")
        app.buttons["closeRecentPhotos"].tap()

        // The series button at the top lists the new series.
        app.buttons["openSeries"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Bridge,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }
}
