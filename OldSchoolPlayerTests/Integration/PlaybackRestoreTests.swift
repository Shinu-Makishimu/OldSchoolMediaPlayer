import XCTest
@testable import OldSchoolPlayer
import SwiftData

@MainActor
final class PlaybackRestoreTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        let schema = Schema([Track.self, MusicFolder.self, AppSettings.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try! ModelContainer(for: schema, configurations: [config])
        context = container.mainContext
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OldSchoolPlaybackRestore_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        container = nil
        context = nil
        super.tearDown()
    }

    private func makePlayer() -> PlayerViewModel {
        PlayerViewModel(audioEngine: AudioEngine(), modelContext: context)
    }

    private func writeSilentWav(name: String, durationSeconds: Double = 2.0) -> URL {
        let sampleRate = 44_100
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let bytesPerSample = Int(bitsPerSample / 8)
        let sampleCount = Int(Double(sampleRate) * durationSeconds)
        let dataSize = sampleCount * Int(channels) * bytesPerSample
        let byteRate = UInt32(sampleRate) * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign = UInt16(Int(channels) * bytesPerSample)
        let chunkSize = UInt32(36 + dataSize)
        let fileURL = tempDir.appendingPathComponent(name)

        var data = Data()
        data.append(Data("RIFF".utf8))
        data.append(contentsOf: withUnsafeBytes(of: chunkSize.littleEndian, Array.init))
        data.append(Data("WAVE".utf8))
        data.append(Data("fmt ".utf8))
        data.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian, Array.init)) // PCM fmt chunk size
        data.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian, Array.init)) // PCM format
        data.append(contentsOf: withUnsafeBytes(of: channels.littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: UInt32(sampleRate).littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: blockAlign.littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: bitsPerSample.littleEndian, Array.init))
        data.append(Data("data".utf8))
        data.append(contentsOf: withUnsafeBytes(of: UInt32(dataSize).littleEndian, Array.init))
        data.append(Data(repeating: 0, count: dataSize))

        try! data.write(to: fileURL)
        return fileURL
    }

    private func makeTrack(fileURL: URL) -> Track {
        Track(
            filePath: fileURL.path,
            title: "Restore Test",
            artist: "Tests",
            album: "Integration",
            trackNumber: 1,
            duration: 2,
            fileName: fileURL.deletingPathExtension().lastPathComponent,
            fileExtension: fileURL.pathExtension,
            folderPath: fileURL.deletingLastPathComponent().path
        )
    }

    private func fetchSettings() -> AppSettings {
        let descriptor = FetchDescriptor<AppSettings>()
        return try! context.fetch(descriptor).first!
    }

    func testPersistPlaybackStateStoresPositionAndPlayingFlag() {
        let player = makePlayer()
        let trackURL = writeSilentWav(name: "persist.wav")
        let track = makeTrack(fileURL: trackURL)
        context.insert(track)
        try? context.save()

        player.playTrack(track)
        player.seek(to: 0.75)
        player.persistPlaybackStateForRelaunch()

        let settings = fetchSettings()
        XCTAssertEqual(settings.lastPlayedTrackPath, track.filePath)
        XCTAssertEqual(settings.lastPlaybackPosition, 0.75, accuracy: 0.15)
    }

    func testRestoreLastPlayedRestoresPausedTrackAndPosition() {
        let trackURL = writeSilentWav(name: "restore-paused.wav")
        let track = makeTrack(fileURL: trackURL)
        context.insert(track)
        let settings = AppSettings(
            lastPlayedTrackPath: track.filePath,
            lastPlaybackPosition: 0.6
        )
        context.insert(settings)
        try? context.save()

        let player = makePlayer()
        player.restoreLastPlayed()

        XCTAssertEqual(player.currentTrack?.filePath, track.filePath)
        XCTAssertEqual(player.playbackState, .paused)
        XCTAssertEqual(player.currentTime, 0.6, accuracy: 0.15)
    }

    func testRestoreLastPlayedStaysPausedAtSavedPosition() {
        let trackURL = writeSilentWav(name: "restore-playing.wav")
        let track = makeTrack(fileURL: trackURL)
        context.insert(track)
        let settings = AppSettings(
            lastPlayedTrackPath: track.filePath,
            lastPlaybackPosition: 0.4
        )
        context.insert(settings)
        try? context.save()

        let player = makePlayer()
        player.restoreLastPlayed()

        XCTAssertEqual(player.currentTrack?.filePath, track.filePath)
        XCTAssertEqual(player.playbackState, .paused)
        XCTAssertEqual(player.currentTime, 0.4, accuracy: 0.15)

        player.play()
        XCTAssertEqual(player.playbackState, .playing)
    }
}
