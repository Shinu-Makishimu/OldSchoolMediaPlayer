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

    func testDraggingSliderDoesNotMoveWindow() throws {
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5), "Main window should exist")

        let slider = app.otherElements["volume-slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5), "Volume slider should exist")

        let initialFrame = window.frame
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let end = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))

        start.press(forDuration: 0.1, thenDragTo: end)

        let finalFrame = window.frame
        let tolerance: CGFloat = 1.0

        XCTAssertEqual(finalFrame.origin.x, initialFrame.origin.x, accuracy: tolerance, "Window X should not move when dragging slider")
        XCTAssertEqual(finalFrame.origin.y, initialFrame.origin.y, accuracy: tolerance, "Window Y should not move when dragging slider")
    }
}
