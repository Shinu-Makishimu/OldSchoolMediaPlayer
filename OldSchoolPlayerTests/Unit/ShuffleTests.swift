import XCTest
@testable import OldSchoolPlayer

final class ShuffleTests: XCTestCase {

    func testShuffleProducesAllElements() {
        let items = Array(0..<100)
        let shuffled = items.shuffled()

        // All elements present
        XCTAssertEqual(Set(shuffled), Set(items))
        XCTAssertEqual(shuffled.count, items.count)
    }

    func testShuffleChangesOrder() {
        // With 100 elements, the probability of shuffle being identical is astronomically low
        let items = Array(0..<100)
        let shuffled = items.shuffled()
        XCTAssertNotEqual(items, shuffled, "Shuffle should change the order (extremely unlikely to be same)")
    }

    func testShufflePreservesStartingTrack() {
        // Simulates the reshuffleQueue logic from PlayerViewModel
        let tracks = (0..<20).map { i in
            Track(filePath: "/test/track\(i).mp3", title: "Track \(i)")
        }

        let startTrack = tracks[5]
        var shuffled = tracks.shuffled()
        if let idx = shuffled.firstIndex(where: { $0.filePath == startTrack.filePath }) {
            shuffled.remove(at: idx)
            shuffled.insert(startTrack, at: 0)
        }

        // First track should be the starting track
        XCTAssertEqual(shuffled.first?.filePath, startTrack.filePath)
        // All tracks should be present
        XCTAssertEqual(Set(shuffled.map(\.filePath)), Set(tracks.map(\.filePath)))
    }

    func testEmptyShuffleIsEmpty() {
        let empty: [Int] = []
        let shuffled = empty.shuffled()
        XCTAssertTrue(shuffled.isEmpty)
    }

    func testSingleElementShuffle() {
        let single = [42]
        let shuffled = single.shuffled()
        XCTAssertEqual(shuffled, [42])
    }
}
