import XCTest
@testable import OldSchoolPlayer
@MainActor
final class AudioEngineTests: XCTestCase {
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
    func testInitialState() {
        XCTAssertEqual(engine.playbackState, .stopped)
        XCTAssertEqual(engine.currentTime, 0)
        XCTAssertEqual(engine.duration, 0)
        XCTAssertNil(engine.currentTrackPath)
    }
    func testDefaultVolume() {
        XCTAssertEqual(engine.volume, 0.7, accuracy: 0.01)
    }
    func testMuteToggle() {
        XCTAssertFalse(engine.isMuted)
        engine.isMuted = true
        XCTAssertTrue(engine.isMuted)
    }
    func testLoadNonexistentFile() {
        engine.loadAndPlay(url: URL(fileURLWithPath: "/nonexistent.mp3"))
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testPlayFromStoppedDoesNothing() {
        engine.play()
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testPauseFromStoppedDoesNothing() {
        engine.pause()
        XCTAssertEqual(engine.playbackState, .stopped)
    }
    func testMutePreservesVolume() {
        engine.volume = 0.8
        engine.isMuted = true
        XCTAssertEqual(engine.volume, 0.8, accuracy: 0.01)
        engine.isMuted = false
        XCTAssertEqual(engine.volume, 0.8, accuracy: 0.01)
    }
}
