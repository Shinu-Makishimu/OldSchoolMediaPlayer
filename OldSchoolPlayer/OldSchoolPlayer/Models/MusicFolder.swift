import Foundation
import SwiftData

@Model
final class MusicFolder {
    @Attribute(.unique) var path: String
    var dateAdded: Date
    var lastScanned: Date?
    var trackCount: Int
    var bookmarkData: Data?

    init(
        path: String,
        dateAdded: Date = Date(),
        lastScanned: Date? = nil,
        trackCount: Int = 0,
        bookmarkData: Data? = nil
    ) {
        self.path = path
        self.dateAdded = dateAdded
        self.lastScanned = lastScanned
        self.trackCount = trackCount
        self.bookmarkData = bookmarkData
    }

    var displayName: String {
        URL(fileURLWithPath: path).lastPathComponent
    }

    var url: URL {
        URL(fileURLWithPath: path)
    }

    var exists: Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }
}
