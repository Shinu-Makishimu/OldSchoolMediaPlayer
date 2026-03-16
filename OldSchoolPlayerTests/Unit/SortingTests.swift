import XCTest
@testable import OldSchoolPlayer

final class SortingTests: XCTestCase {

    // MARK: - Track Display Fallback

    func testDisplayTitleFallsBackToFileName() {
        let track = Track(filePath: "/test/song.mp3", fileName: "song")
        XCTAssertEqual(track.displayTitle, "song")
    }

    func testDisplayTitleUsesMetadataWhenPresent() {
        let track = Track(filePath: "/test/song.mp3", title: "My Song", fileName: "song")
        XCTAssertEqual(track.displayTitle, "My Song")
    }

    func testDisplayArtistFallback() {
        let track = Track(filePath: "/test/song.mp3")
        XCTAssertEqual(track.displayArtist, "Unknown Artist")
    }

    func testDisplayArtistUsesMetadata() {
        let track = Track(filePath: "/test/song.mp3", artist: "Test Artist")
        XCTAssertEqual(track.displayArtist, "Test Artist")
    }

    func testDisplayAlbumFallback() {
        let track = Track(filePath: "/test/song.mp3")
        XCTAssertEqual(track.displayAlbum, "Unknown Album")
    }

    func testDisplayAlbumUsesMetadata() {
        let track = Track(filePath: "/test/song.mp3", album: "Test Album")
        XCTAssertEqual(track.displayAlbum, "Test Album")
    }

    // MARK: - Duration Formatting

    func testFormattedDuration() {
        let track = Track(filePath: "/test/song.mp3", duration: 185)
        XCTAssertEqual(track.formattedDuration, "3:05")
    }

    func testFormattedDurationZero() {
        let track = Track(filePath: "/test/song.mp3", duration: 0)
        XCTAssertEqual(track.formattedDuration, "0:00")
    }

    func testFormattedDurationShort() {
        let track = Track(filePath: "/test/song.mp3", duration: 5)
        XCTAssertEqual(track.formattedDuration, "0:05")
    }

    // MARK: - Supported Extensions

    func testSupportedFormats() {
        XCTAssertTrue(Track.isSupported(url: URL(fileURLWithPath: "/test/song.mp3")))
        XCTAssertTrue(Track.isSupported(url: URL(fileURLWithPath: "/test/song.m4a")))
        XCTAssertTrue(Track.isSupported(url: URL(fileURLWithPath: "/test/song.aac")))
        XCTAssertTrue(Track.isSupported(url: URL(fileURLWithPath: "/test/song.wav")))
        XCTAssertTrue(Track.isSupported(url: URL(fileURLWithPath: "/test/song.aiff")))
        XCTAssertTrue(Track.isSupported(url: URL(fileURLWithPath: "/test/song.flac")))
    }

    func testUnsupportedFormats() {
        XCTAssertFalse(Track.isSupported(url: URL(fileURLWithPath: "/test/doc.pdf")))
        XCTAssertFalse(Track.isSupported(url: URL(fileURLWithPath: "/test/img.png")))
        XCTAssertFalse(Track.isSupported(url: URL(fileURLWithPath: "/test/video.mp4")))
        XCTAssertFalse(Track.isSupported(url: URL(fileURLWithPath: "/test/archive.zip")))
    }

    // MARK: - Sort Field Labels

    func testSortFieldLabels() {
        XCTAssertEqual(SortField.title.label, "Title")
        XCTAssertEqual(SortField.artist.label, "Artist")
        XCTAssertEqual(SortField.album.label, "Album")
        XCTAssertEqual(SortField.duration.label, "Duration")
        XCTAssertEqual(SortField.trackNumber.label, "Track #")
    }

    // MARK: - Sorting Logic

    func testSortByTitleAscending() {
        let tracks = [
            Track(filePath: "/c.mp3", title: "Cello Suite"),
            Track(filePath: "/a.mp3", title: "Autumn Leaves"),
            Track(filePath: "/b.mp3", title: "Blue Moon"),
        ]
        let sorted = tracks.sorted {
            $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending
        }
        XCTAssertEqual(sorted.map(\.displayTitle), ["Autumn Leaves", "Blue Moon", "Cello Suite"])
    }

    func testSortByTitleDescending() {
        let tracks = [
            Track(filePath: "/c.mp3", title: "Cello Suite"),
            Track(filePath: "/a.mp3", title: "Autumn Leaves"),
            Track(filePath: "/b.mp3", title: "Blue Moon"),
        ]
        let sorted = tracks.sorted {
            $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedDescending
        }
        XCTAssertEqual(sorted.map(\.displayTitle), ["Cello Suite", "Blue Moon", "Autumn Leaves"])
    }

    func testSortByArtist() {
        let tracks = [
            Track(filePath: "/a.mp3", artist: "Zed"),
            Track(filePath: "/b.mp3", artist: "Alpha"),
            Track(filePath: "/c.mp3", artist: "Middle"),
        ]
        let sorted = tracks.sorted {
            $0.displayArtist.localizedCaseInsensitiveCompare($1.displayArtist) == .orderedAscending
        }
        XCTAssertEqual(sorted.map(\.displayArtist), ["Alpha", "Middle", "Zed"])
    }

    func testSortByDuration() {
        let tracks = [
            Track(filePath: "/a.mp3", duration: 300),
            Track(filePath: "/b.mp3", duration: 100),
            Track(filePath: "/c.mp3", duration: 200),
        ]
        let sorted = tracks.sorted { $0.duration < $1.duration }
        XCTAssertEqual(sorted.map(\.duration), [100, 200, 300])
    }
}
