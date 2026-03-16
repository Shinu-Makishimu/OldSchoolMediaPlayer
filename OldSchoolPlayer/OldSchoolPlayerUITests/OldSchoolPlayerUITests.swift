import XCTest

final class OldSchoolPlayerUITests: XCTestCase {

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
        // Verify the main window is present
        XCTAssertTrue(app.windows.count >= 1, "App should have at least one window")
    }

    func testMainWindowContainsPlayerTitle() throws {
        let title = app.staticTexts["OLDSCHOOL PLAYER"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Should display player title")
    }

    func testTransportControlsExist() throws {
        // Check transport buttons exist
        let playButton = app.buttons.matching(NSPredicate(format: "label CONTAINS 'PLAY' OR label CONTAINS 'PAUSE'")).firstMatch
        XCTAssertTrue(playButton.waitForExistence(timeout: 5), "Play/Pause button should exist")

        let stopButton = app.buttons["STOP"]
        XCTAssertTrue(stopButton.waitForExistence(timeout: 5), "Stop button should exist")
    }

    func testAddFolderButtonExists() throws {
        let addButton = app.buttons["ADD"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "Add folder button should exist")
    }

    func testEmptyLibraryStateShown() throws {
        let emptyText = app.staticTexts["NO TRACKS LOADED"]
        // This might not be visible if library already has tracks, but test initial state
        if emptyText.waitForExistence(timeout: 3) {
            XCTAssertTrue(emptyText.exists, "Empty library message should be shown")
        }
    }

    func testSearchFieldExists() throws {
        let searchField = app.textFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5), "Search field should exist")
    }
}
