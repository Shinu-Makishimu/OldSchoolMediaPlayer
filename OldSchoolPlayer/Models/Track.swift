import Foundation
import SwiftData
import UniformTypeIdentifiers

@Model
final class Track {
    @Attribute(.unique) var filePath: String
    var title: String
    var artist: String
    var album: String
    var trackNumber: Int
    var duration: TimeInterval
    var fileName: String
    var fileExtension: String
    var folderPath: String
    var dateAdded: Date
    var lastVerified: Date

    init(
        filePath: String,
        title: String = "",
        artist: String = "",
        album: String = "",
        trackNumber: Int = 0,
        duration: TimeInterval = 0,
        fileName: String = "",
        fileExtension: String = "",
        folderPath: String = "",
        dateAdded: Date = Date(),
        lastVerified: Date = Date()
    ) {
        self.filePath = filePath
        self.title = title
        self.artist = artist
        self.album = album
        self.trackNumber = trackNumber
        self.duration = duration
        self.fileName = fileName
        self.fileExtension = fileExtension
        self.folderPath = folderPath
        self.dateAdded = dateAdded
        self.lastVerified = lastVerified
    }

    var displayTitle: String {
        title.isEmpty ? fileName : title
    }

    var displayArtist: String {
        artist.isEmpty ? "Unknown Artist" : artist
    }

    var displayAlbum: String {
        album.isEmpty ? "Unknown Album" : album
    }

    var formattedDuration: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var fileURL: URL {
        URL(fileURLWithPath: filePath)
    }

    var fileExists: Bool {
        FileManager.default.fileExists(atPath: filePath)
    }
}

extension Track {
    static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "aiff", "aif", "flac", "alac", "caf"
    ]

    static func isSupported(url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    static let supportedContentTypes: [UTType] = [
        .mp3, .mpeg4Audio, .aiff, .wav,
        UTType("public.flac") ?? .audio,
        UTType("org.xiph.flac") ?? .audio,
        .audio
    ]
}
