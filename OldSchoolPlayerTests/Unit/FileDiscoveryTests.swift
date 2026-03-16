import XCTest
@testable import OldSchoolPlayer
import SwiftData
@MainActor
final class FileDiscoveryTests: XCTestCase {
    var tempDir: URL!
    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OldSchoolTest_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }
    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }
    private func createFakeFile(name: String, in dir: URL? = nil) {
        let fileURL = (dir ?? tempDir).appendingPathComponent(name)
        FileManager.default.createFile(atPath: fileURL.path, contents: Data([0x00]), attributes: nil)
    }
    func testDiscoverAudioFiles() {
        createFakeFile(name: "song1.mp3")
        createFakeFile(name: "song2.m4a")
        createFakeFile(name: "notaudio.txt")
        let schema = Schema([Track.self, MusicFolder.self, AppSettings.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])
        let service = LibraryService(modelContainer: container)
        let files = service.discoverAudioFiles(in: tempDir)
        XCTAssertEqual(files.count, 2)
    }
    func testDiscoverRecursive() {
        createFakeFile(name: "root.mp3")
        let subdir = tempDir.appendingPathComponent("sub")
        try! FileManager.default.createDirectory(at: subdir, withIntermediateDirectories: true)
        createFakeFile(name: "nested.flac", in: subdir)
        let schema = Schema([Track.self, MusicFolder.self, AppSettings.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])
        let service = LibraryService(modelContainer: container)
        let files = service.discoverAudioFiles(in: tempDir)
        XCTAssertEqual(files.count, 2)
    }
    func testDiscoverSkipsHidden() {
        createFakeFile(name: ".hidden.mp3")
        createFakeFile(name: "visible.mp3")
        let schema = Schema([Track.self, MusicFolder.self, AppSettings.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])
        let service = LibraryService(modelContainer: container)
        let files = service.discoverAudioFiles(in: tempDir)
        XCTAssertEqual(files.count, 1)
    }
}
