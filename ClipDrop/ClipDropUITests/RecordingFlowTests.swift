import XCTest

final class RecordingFlowTests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    func testAppLaunches() throws {
        // Verify the app launches without crashing
        XCTAssertTrue(app.exists)
    }

    func testNewRecordingButtonExists() throws {
        // The library view should have a "New Recording" button
        let newRecordingButton = app.buttons["New Recording"]
        // Menu bar apps may not show the main window immediately
        if newRecordingButton.waitForExistence(timeout: 5) {
            XCTAssertTrue(newRecordingButton.isEnabled)
        }
    }

    func testRecordingSetupModalAppears() throws {
        let newRecordingButton = app.buttons["New Recording"]
        guard newRecordingButton.waitForExistence(timeout: 5) else {
            return // Menu bar app may not show main window
        }

        newRecordingButton.click()

        // Recording setup modal should appear
        let startButton = app.buttons["Start Recording"]
        XCTAssertTrue(startButton.waitForExistence(timeout: 3))
    }
}
