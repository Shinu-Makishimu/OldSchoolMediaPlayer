import XCTest
@testable import OldSchoolPlayer
import SwiftData

@MainActor
final class SelectionAndReorderTests: XCTestCase {

    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUp() {
        super.setUp()
        let schema = Schema([Track.self, MusicFolder.self, AppSettings.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try! ModelContainer(for: schema, configurations: [config])
        context = container.mainContext
    }

    private func makePlayer() -> PlayerViewModel {
        PlayerViewModel(audioEngine: AudioEngine(), modelContext: context)
    }

    private func makeTracks(_ count: Int) -> [Track] {
        (0..<count).map { Track(filePath: "/test/track\($0).mp3", fileName: "track\($0)") }
    }

    // MARK: - Remove Tracks

    func testRemoveTracksFromQueue() {
        let player = makePlayer()
        let tracks = makeTracks(5)
        player.setQueue(tracks: tracks, startingAt: 0)

        player.removeTracks(filePaths: Set([tracks[1].filePath, tracks[3].filePath]))

        XCTAssertEqual(player.queue.count, 3)
        XCTAssertFalse(player.queue.contains(where: { $0.filePath == tracks[1].filePath }))
        XCTAssertFalse(player.queue.contains(where: { $0.filePath == tracks[3].filePath }))
    }

    func testRemoveCurrentlyPlayingStops() {
        let player = makePlayer()
        let tracks = makeTracks(3)
        player.setQueue(tracks: tracks, startingAt: 1)

        player.removeTracks(filePaths: Set([tracks[1].filePath]))

        XCTAssertNil(player.currentTrack)
        XCTAssertEqual(player.playbackState, .stopped)
    }

    func testRemoveTracksNotCurrentlyPlaying() {
        let player = makePlayer()
        let tracks = makeTracks(5)
        player.setQueue(tracks: tracks, startingAt: 0)

        // Remove tracks that are not the "current" one
        // Note: with fake files, playTrack won't set currentTrack (file doesn't exist)
        // so removeTracks simply removes from queue without index adjustment
        player.removeTracks(filePaths: Set([tracks[2].filePath, tracks[4].filePath]))

        XCTAssertEqual(player.queue.count, 3)
        XCTAssertTrue(player.queue.contains(where: { $0.filePath == tracks[0].filePath }))
        XCTAssertTrue(player.queue.contains(where: { $0.filePath == tracks[1].filePath }))
        XCTAssertTrue(player.queue.contains(where: { $0.filePath == tracks[3].filePath }))
    }

    func testRemoveAllTracksEmptiesQueue() {
        let player = makePlayer()
        let tracks = makeTracks(3)
        player.setQueue(tracks: tracks, startingAt: 0)

        player.removeTracks(filePaths: Set(tracks.map(\.filePath)))

        XCTAssertTrue(player.queue.isEmpty)
        XCTAssertEqual(player.playbackState, .stopped)
    }

    func testRemoveEmptySetDoesNothing() {
        let player = makePlayer()
        let tracks = makeTracks(3)
        player.setQueue(tracks: tracks, startingAt: 1)

        player.removeTracks(filePaths: Set())

        XCTAssertEqual(player.queue.count, 3)
        XCTAssertEqual(player.currentIndex, 1)
    }

    // MARK: - Reorder

    func testReorderQueueMovesElements() {
        let player = makePlayer()
        let tracks = makeTracks(5)
        player.setQueue(tracks: tracks, startingAt: 0)

        // Move first track to the end
        player.moveTracksInQueue(fromOffsets: IndexSet(integer: 0), toOffset: 5)

        XCTAssertEqual(player.queue.count, 5)
        // track0 should now be last
        XCTAssertEqual(player.queue.last?.filePath, tracks[0].filePath)
        // track1 should now be first
        XCTAssertEqual(player.queue.first?.filePath, tracks[1].filePath)
    }

    func testReorderPreservesAllTracks() {
        let player = makePlayer()
        let tracks = makeTracks(5)
        player.setQueue(tracks: tracks, startingAt: 0)

        player.moveTracksInQueue(fromOffsets: IndexSet(integer: 3), toOffset: 1)

        XCTAssertEqual(player.queue.count, 5)
        XCTAssertEqual(Set(player.queue.map(\.filePath)), Set(tracks.map(\.filePath)))
    }

    // MARK: - Shuffle + Remove

    func testRemoveWithShuffleUpdatesShuffledQueue() {
        let player = makePlayer()
        let tracks = makeTracks(5)
        player.isShuffleEnabled = true
        player.setQueue(tracks: tracks, startingAt: 0)

        player.removeTracks(filePaths: Set([tracks[2].filePath]))

        XCTAssertEqual(player.queue.count, 4)
        XCTAssertEqual(player.shuffledQueue.count, 4)
        XCTAssertFalse(player.shuffledQueue.contains(where: { $0.filePath == tracks[2].filePath }))
    }
}
