import XCTest
@testable import OldSchoolPlayer
import SwiftData

@MainActor
final class DropHandlingTests: XCTestCase {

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
            .appendingPathComponent("OldSchoolDropTest_\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    private func createFakeFile(name: String, in dir: URL? = nil) -> URL {
        let fileURL = (dir ?? tempDir).appendingPathComponent(name)
        FileManager.default.createFile(atPath: fileURL.path, contents: Data([0x00]), attributes: nil)
        return fileURL
    }

    // MARK: - indexFiles tests

    func testIndexFilesFilterNonAudio() async {
        let mp3 = createFakeFile(name: "song.mp3")
        let txt = createFakeFile(name: "readme.txt")
        let jpg = createFakeFile(name: "cover.jpg")

        let service = LibraryService(modelContainer: container)
        let count = await service.indexFiles(at: [mp3, txt, jpg], context: context)

        XCTAssertEqual(count, 1, "Only the mp3 file should be indexed")
    }

    func testIndexFilesHandlesDuplicates() async {
        let mp3 = createFakeFile(name: "song.mp3")

        let service = LibraryService(modelContainer: container)
        let count1 = await service.indexFiles(at: [mp3], context: context)
        let count2 = await service.indexFiles(at: [mp3], context: context)

        XCTAssertEqual(count1, 1)
        XCTAssertEqual(count2, 1) // indexTrack still runs but updates lastVerified

        // Only one track in the database
        let descriptor = FetchDescriptor<Track>()
        let tracks = try! context.fetch(descriptor)
        XCTAssertEqual(tracks.count, 1)
    }

    func testIndexFilesEmptyArray() async {
        let service = LibraryService(modelContainer: container)
        let count = await service.indexFiles(at: [], context: context)
        XCTAssertEqual(count, 0)
    }

    // MARK: - appendToQueue tests

    func testAppendToQueuePreservesCurrentIndex() {
        let engine = AudioEngine()
        let playerVM = PlayerViewModel(audioEngine: engine, modelContext: context)

        let track1 = Track(filePath: "/test/a.mp3", fileName: "a")
        let track2 = Track(filePath: "/test/b.mp3", fileName: "b")
        let track3 = Track(filePath: "/test/c.mp3", fileName: "c")

        playerVM.setQueue(tracks: [track1, track2], startingAt: 1)
        let indexBefore = playerVM.currentIndex

        playerVM.appendToQueue(tracks: [track3])

        XCTAssertEqual(playerVM.queue.count, 3)
        XCTAssertEqual(playerVM.currentIndex, indexBefore)
    }

    func testAppendToEmptyQueue() {
        let engine = AudioEngine()
        let playerVM = PlayerViewModel(audioEngine: engine, modelContext: context)

        let track = Track(filePath: "/test/a.mp3", fileName: "a")
        playerVM.appendToQueue(tracks: [track])

        XCTAssertEqual(playerVM.queue.count, 1)
        // Should not auto-play
        XCTAssertEqual(playerVM.playbackState, .stopped)
    }

    func testAppendEmptyArrayDoesNothing() {
        let engine = AudioEngine()
        let playerVM = PlayerViewModel(audioEngine: engine, modelContext: context)

        let track = Track(filePath: "/test/a.mp3", fileName: "a")
        playerVM.setQueue(tracks: [track], startingAt: 0)
        let countBefore = playerVM.queue.count

        playerVM.appendToQueue(tracks: [])

        XCTAssertEqual(playerVM.queue.count, countBefore)
    }
}
