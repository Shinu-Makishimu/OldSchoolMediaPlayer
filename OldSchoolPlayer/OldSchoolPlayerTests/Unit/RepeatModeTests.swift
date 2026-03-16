import XCTest
@testable import OldSchoolPlayer

final class RepeatModeTests: XCTestCase {

    func testRepeatModeNone() {
        let mode = RepeatMode.none
        XCTAssertEqual(mode.rawValue, 0)
        XCTAssertEqual(mode.label, "Off")
    }

    func testRepeatModeAll() {
        let mode = RepeatMode.all
        XCTAssertEqual(mode.rawValue, 1)
        XCTAssertEqual(mode.label, "All")
    }

    func testRepeatModeOne() {
        let mode = RepeatMode.one
        XCTAssertEqual(mode.rawValue, 2)
        XCTAssertEqual(mode.label, "One")
    }

    func testRepeatModeCycling() {
        var mode = RepeatMode.none
        mode = mode.next()
        XCTAssertEqual(mode, .all)
        mode = mode.next()
        XCTAssertEqual(mode, .one)
        mode = mode.next()
        XCTAssertEqual(mode, .none)
    }

    func testRepeatModeSystemImages() {
        XCTAssertEqual(RepeatMode.none.systemImage, "repeat")
        XCTAssertEqual(RepeatMode.all.systemImage, "repeat")
        XCTAssertEqual(RepeatMode.one.systemImage, "repeat.1")
    }

    func testAllCases() {
        XCTAssertEqual(RepeatMode.allCases.count, 3)
        XCTAssertEqual(RepeatMode.allCases, [.none, .all, .one])
    }
}
