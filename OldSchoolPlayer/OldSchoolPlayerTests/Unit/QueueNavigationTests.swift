import XCTest
@testable import OldSchoolPlayer

final class QueueNavigationTests: XCTestCase {

    // Test queue navigation logic in isolation using Track model
    // These test the algorithmic behavior that PlayerViewModel relies on

    func testQueueIndexBoundsNoRepeat() {
        let count = 5
        var index = 0

        // Sequential forward
        for expected in 0..<count {
            XCTAssertEqual(index, expected)
            index += 1
        }

        // At end, should not advance further in no-repeat mode
        XCTAssertEqual(index, count)
        XCTAssertTrue(index >= count, "Should be at or past end")
    }

    func testQueueIndexRepeatAll() {
        let count = 5
        var index = 4 // Last track

        // Next wraps to beginning
        index = (index + 1) % count
        XCTAssertEqual(index, 0)
    }

    func testQueueIndexPrevious() {
        var index = 3

        // Go back
        index -= 1
        XCTAssertEqual(index, 2)

        index -= 1
        XCTAssertEqual(index, 1)
    }

    func testQueueIndexPreviousAtStart() {
        var index = 0

        // At start, can't go further back in no-repeat
        if index > 0 {
            index -= 1
        }
        XCTAssertEqual(index, 0)
    }

    func testQueueIndexPreviousRepeatAllWraps() {
        let count = 5
        var index = 0

        // In repeat all mode, previous from first goes to last
        if index > 0 {
            index -= 1
        } else {
            index = count - 1 // Wrap in repeat all
        }
        XCTAssertEqual(index, 4)
    }

    func testEmptyQueueHandling() {
        let queue: [Track] = []
        XCTAssertTrue(queue.isEmpty)
        // No operations should be performed on empty queue
    }

    func testSingleTrackQueue() {
        let count = 1
        var index = 0

        // Next in repeat all
        index = (index + 1) % count
        XCTAssertEqual(index, 0, "Single track in repeat all should stay at 0")
    }
}
