import XCTest
@testable import OldSchoolPlayer
import SwiftData
@MainActor
final class LibraryIntegrationTests: XCTestCase {
    var container: ModelContainer!
    var context: ModelContext!
    var tempDir: URL!
    override func setUp() {
        super.setUp()
        let schema = Schema([Track.self, MusicFolder.self, AppSettings.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try! ModelContainer(for: schema, configurations: [config])
        context = container.mainContext
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OldSchoolIntTest_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }
    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }
    func testAddMusicFolder() {
        let folder = MusicFolder(path: tempDir.path)
        context.insert(folder)
        try? context.save()
        let descriptor = FetchDescriptor<MusicFolder>()
        let folders = try! context.fetch(descriptor)
        XCTAssertEqual(folders.count, 1)
        XCTAssertEqual(folders.first?.path, tempDir.path)
    }
    func testTrackPersistence() {
        let track = Track(filePath: "/test/song.mp3", title: "Test Song", artist: "Test Artist",
                          album: "Test Album", trackNumber: 1, duration: 180,
                          fileName: "song", fileExtension: "mp3", folderPath: "/test")
        context.insert(track)
        try? context.save()
        let descriptor = FetchDescriptor<Track>()
        let tracks = try! context.fetch(descriptor)
        XCTAssertEqual(tracks.count, 1)
        XCTAssertEqual(tracks.first?.title, "Test Song")
    }
    func testSettingsPersistence() {
        let settings = AppSettings(volume: 0.5, isMuted: true, isShuffleEnabled: true,
                                   repeatMode: 2, sortField: "artist", sortAscending: false)
        context.insert(settings)
        try? context.save()
        let descriptor = FetchDescriptor<AppSettings>()
        let loaded = try! context.fetch(descriptor).first!
        XCTAssertEqual(loaded.volume, 0.5, accuracy: 0.01)
        XCTAssertTrue(loaded.isMuted)
        XCTAssertEqual(loaded.repeatMode, 2)
    }
    func testTrackFileExistsCheck() {
        let track = Track(filePath: "/definitely/not/a/real/path.mp3")
        XCTAssertFalse(track.fileExists)
    }
    func testMusicFolderExistsCheck() {
        let validFolder = MusicFolder(path: tempDir.path)
        XCTAssertTrue(validFolder.exists)
        let invalidFolder = MusicFolder(path: "/not/a/real/folder")
        XCTAssertFalse(invalidFolder.exists)
    }
}
