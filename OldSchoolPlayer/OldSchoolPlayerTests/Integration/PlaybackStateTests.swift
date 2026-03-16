import XCTest
@testable import OldSchoolPlayer
@MainActor
final class PlaybackStateTests: XCTestCase {
    var engine: AudioEngine!
    override func setUp() {
        super.setUp()
        engine = AudioEngine()
    }
    override func tearDown() {
        engine.stop()
        engine = nil
        super.tearDown()
    }
    func testInitialStateStopped() {
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testStopFromStoppedStaysStopped() {
        engine.stop()
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testPlayRequiresLoadedTrack() {
        engine.play()
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testPauseFromStoppedDoesNothing() {
        engine.pause()
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testTogglePlayPauseFromStoppedDoesNothing() {
        engine.togglePlayPause()
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testLoadInvalidFileStaysStopped() {
        engine.loadAndPlay(url: URL(fileURLWithPath: "/nonexistent.mp3"))
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testVolumeChanges() {
        engine.volume = 0.0
        engine.volume = 1.0
        XCTAssertEqual(engine.volume, 1.0, accuracy: 0.01)
    }
    func testMutePreservesVolume() {
        engine.volume = 0.8
        engine.isMuted = true
        XCTAssertEqual(engine.volume, 0.8, accuracy: 0.01)
        engine.isMuted = false
        XCTAssertEqual(engine.volume, 0.8, accuracy: 0.01)
    }
    func testPlaybackStateEquatable() {
        XCTAssertEqual(PlaybackState.stopped, PlaybackState.stopped)
        XCTAssertEqual(PlaybackState.playing, PlaybackState.playing)
        XCTAssertNotEqual(PlaybackState.playing, PlaybackState.stopped)
    }
}
