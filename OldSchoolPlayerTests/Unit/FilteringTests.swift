import XCTest
@testable import OldSchoolPlayer

final class FilteringTests: XCTestCase {

    private var tracks: [Track]!

    override func setUp() {
        super.setUp()
        tracks = [
            Track(filePath: "/a.mp3", title: "Bohemian Rhapsody", artist: "Queen", album: "A Night at the Opera", fileName: "bohemian_rhapsody"),
            Track(filePath: "/b.mp3", title: "Stairway to Heaven", artist: "Led Zeppelin", album: "Led Zeppelin IV", fileName: "stairway"),
            Track(filePath: "/c.mp3", title: "Hotel California", artist: "Eagles", album: "Hotel California", fileName: "hotel_california"),
            Track(filePath: "/d.mp3", title: "Imagine", artist: "John Lennon", album: "Imagine", fileName: "imagine"),
            Track(filePath: "/e.mp3", title: "", artist: "", album: "", fileName: "unknown_track"),
        ]
    }

    private func filterTracks(query: String) -> [Track] {
        guard !query.isEmpty else { return tracks }
        let lowered = query.lowercased()
        return tracks.filter { track in
            track.displayTitle.lowercased().contains(lowered) ||
            track.displayArtist.lowercased().contains(lowered) ||
            track.displayAlbum.lowercased().contains(lowered) ||
            track.fileName.lowercased().contains(lowered)
        }
    }

    func testFilterByTitle() {
        let results = filterTracks(query: "bohemian")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.displayTitle, "Bohemian Rhapsody")
    }

    func testFilterByArtist() {
        let results = filterTracks(query: "queen")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.displayArtist, "Queen")
    }

    func testFilterByAlbum() {
        let results = filterTracks(query: "hotel california")
        // Matches both the track title and album name for /c.mp3
        XCTAssertTrue(results.contains(where: { $0.filePath == "/c.mp3" }))
    }

    func testFilterByFileName() {
        let results = filterTracks(query: "unknown_track")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.filePath, "/e.mp3")
    }

    func testFilterCaseInsensitive() {
        let results = filterTracks(query: "QUEEN")
        XCTAssertEqual(results.count, 1)
    }

    func testFilterEmptyQuery() {
        let results = filterTracks(query: "")
        // Empty query contains everything (all strings contain "")
        XCTAssertEqual(results.count, tracks.count)
    }

    func testFilterNoMatch() {
        let results = filterTracks(query: "xyznotfound")
        XCTAssertTrue(results.isEmpty)
    }

    func testFilterPartialMatch() {
        let results = filterTracks(query: "led")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.displayArtist, "Led Zeppelin")
    }

    func testFallbackDisplayForMissingMetadata() {
        let track = tracks[4] // empty metadata
        XCTAssertEqual(track.displayTitle, "unknown_track")
        XCTAssertEqual(track.displayArtist, "Unknown Artist")
        XCTAssertEqual(track.displayAlbum, "Unknown Album")
    }
}
