import Foundation
import SwiftData
import AVFoundation

@Observable @MainActor
final class LibraryService {
    private(set) var isScanning: Bool = false
    private(set) var scanProgress: String = ""

    private let modelContainer: ModelContainer

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
    }

    // MARK: - Folder Scanning

    @MainActor
    func scanFolder(at url: URL, context: ModelContext) async {
        isScanning = true
        scanProgress = "Scanning \(url.lastPathComponent)..."

        let audioFiles = discoverAudioFiles(in: url)
        scanProgress = "Found \(audioFiles.count) audio files. Indexing..."

        for (index, fileURL) in audioFiles.enumerated() {
            if index % 50 == 0 {
                scanProgress = "Indexing \(index)/\(audioFiles.count)..."
            }
            await indexTrack(at: fileURL, folderPath: url.path, context: context)
        }

        // Update folder record
        let folderPath = url.path
        let descriptor = FetchDescriptor<MusicFolder>(
            predicate: #Predicate { $0.path == folderPath }
        )
        if let folder = try? context.fetch(descriptor).first {
            folder.lastScanned = Date()
            folder.trackCount = audioFiles.count
        }

        try? context.save()

        scanProgress = "Done. Indexed \(audioFiles.count) tracks."
        isScanning = false
        Logger.log("Scanned folder \(url.lastPathComponent): \(audioFiles.count) tracks")
    }

    // MARK: - Individual File Indexing

    /// Indexes individual audio files (e.g. from drag-and-drop).
    /// Returns the number of newly indexed tracks.
    @MainActor
    @discardableResult
    func indexFiles(at urls: [URL], context: ModelContext) async -> Int {
        isScanning = true
        scanProgress = "Indexing \(urls.count) file(s)..."

        var indexedCount = 0
        for (index, fileURL) in urls.enumerated() {
            guard Track.isSupported(url: fileURL) else { continue }
            if index % 50 == 0 {
                scanProgress = "Indexing \(index + 1)/\(urls.count)..."
            }
            let folderPath = fileURL.deletingLastPathComponent().path
            await indexTrack(at: fileURL, folderPath: folderPath, context: context)
            indexedCount += 1
        }

        try? context.save()
        scanProgress = "Done. Indexed \(indexedCount) file(s)."
        isScanning = false
        Logger.log("Indexed \(indexedCount) dropped files")
        return indexedCount
    }

    @MainActor
    func rescanAllFolders(context: ModelContext) async {
        isScanning = true
        let descriptor = FetchDescriptor<MusicFolder>()
        guard let folders = try? context.fetch(descriptor) else {
            isScanning = false
            return
        }

        for folder in folders {
            let url = URL(fileURLWithPath: folder.path)
            guard folder.exists else {
                Logger.log("Folder missing: \(folder.path)", level: .warning)
                continue
            }
            await scanFolder(at: url, context: context)
        }
        isScanning = false
    }

    @MainActor
    func removeFolder(_ folder: MusicFolder, context: ModelContext) {
        let folderPath = folder.path
        let trackDescriptor = FetchDescriptor<Track>(
            predicate: #Predicate { $0.folderPath == folderPath }
        )
        if let tracks = try? context.fetch(trackDescriptor) {
            for track in tracks {
                context.delete(track)
            }
        }
        context.delete(folder)
        try? context.save()
        Logger.log("Removed folder and \(folderPath) tracks")
    }

    @MainActor
    func verifyTracks(context: ModelContext) {
        let descriptor = FetchDescriptor<Track>()
        guard let tracks = try? context.fetch(descriptor) else { return }
        var removedCount = 0
        for track in tracks {
            if !track.fileExists {
                context.delete(track)
                removedCount += 1
            }
        }
        if removedCount > 0 {
            try? context.save()
            Logger.log("Removed \(removedCount) tracks with missing files")
        }
    }

    @MainActor
    func reapplyEncodingFix(context: ModelContext) {
        let descriptor = FetchDescriptor<Track>()
        guard let tracks = try? context.fetch(descriptor) else { return }
        var fixedCount = 0
        for track in tracks {
            var changed = false
            let fixedTitle = Self.fixEncodingIfNeeded(track.title)
            if fixedTitle != track.title { track.title = fixedTitle; changed = true }
            let fixedArtist = Self.fixEncodingIfNeeded(track.artist)
            if fixedArtist != track.artist { track.artist = fixedArtist; changed = true }
            let fixedAlbum = Self.fixEncodingIfNeeded(track.album)
            if fixedAlbum != track.album { track.album = fixedAlbum; changed = true }
            if changed { fixedCount += 1 }
        }
        if fixedCount > 0 {
            try? context.save()
            Logger.log("Re-applied encoding fix to \(fixedCount) tracks")
        }
    }

    // MARK: - File Discovery

    func discoverAudioFiles(in directory: URL) -> [URL] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .contentTypeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            Logger.log("Cannot enumerate directory: \(directory.path)", level: .error)
            return []
        }

        var audioFiles: [URL] = []
        for case let fileURL as URL in enumerator {
            if Track.isSupported(url: fileURL) {
                audioFiles.append(fileURL)
            }
        }
        return audioFiles.sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    // MARK: - Metadata Extraction

    @MainActor
    private func indexTrack(at url: URL, folderPath: String, context: ModelContext) async {
        let filePath = url.path

        // Check if already indexed
        let descriptor = FetchDescriptor<Track>(
            predicate: #Predicate { $0.filePath == filePath }
        )
        if let existing = try? context.fetch(descriptor).first {
            existing.lastVerified = Date()
            return
        }

        let metadata = await extractMetadata(from: url)

        let track = Track(
            filePath: filePath,
            title: metadata.title,
            artist: metadata.artist,
            album: metadata.album,
            trackNumber: metadata.trackNumber,
            duration: metadata.duration,
            fileName: url.deletingPathExtension().lastPathComponent,
            fileExtension: url.pathExtension.lowercased(),
            folderPath: folderPath,
            dateAdded: Date(),
            lastVerified: Date()
        )
        context.insert(track)
    }

    private func extractMetadata(from url: URL) async -> TrackMetadata {
        let asset = AVURLAsset(url: url)
        var metadata = TrackMetadata()

        // Get duration
        do {
            let cmDuration = try await asset.load(.duration)
            metadata.duration = CMTimeGetSeconds(cmDuration)
            if metadata.duration.isNaN || metadata.duration.isInfinite {
                metadata.duration = 0
            }
        } catch {
            Logger.log("Failed to load duration for \(url.lastPathComponent): \(error.localizedDescription)", level: .warning)
        }

        // Get metadata tags
        do {
            let formats = try await asset.load(.availableMetadataFormats)
            for format in formats {
                let items = try await asset.loadMetadata(for: format)
                for item in items {
                    guard let key = item.commonKey?.rawValue else { continue }
                    switch key {
                    case "title":
                        if let val = try? await item.load(.stringValue) {
                            metadata.title = Self.fixEncodingIfNeeded(val)
                        }
                    case "artist":
                        if let val = try? await item.load(.stringValue) {
                            metadata.artist = Self.fixEncodingIfNeeded(val)
                        }
                    case "albumName":
                        if let val = try? await item.load(.stringValue) {
                            metadata.album = Self.fixEncodingIfNeeded(val)
                        }
                    case "type":
                        // Track number sometimes stored here
                        break
                    default:
                        break
                    }
                }

                // Try ID3-specific track number
                let allItems = try await asset.loadMetadata(for: format)
                for item in allItems {
                    if let identifier = item.identifier {
                        if identifier == .id3MetadataTrackNumber ||
                            identifier == .iTunesMetadataTrackNumber {
                            if let val = try? await item.load(.stringValue),
                               let num = Int(val.components(separatedBy: "/").first ?? "") {
                                metadata.trackNumber = num
                            }
                        }
                    }
                }
            }
        } catch {
            Logger.log("Metadata read error for \(url.lastPathComponent): \(error.localizedDescription)", level: .warning)
        }

        return metadata
    }

    // MARK: - Encoding Fix

    /// Detects and fixes Cyrillic text that was incorrectly decoded as Latin-1.
    ///
    /// Many MP3 files from the 2000s (especially Russian) have ID3 tags where
    /// Windows-1251 (Cyrillic) bytes are stored with encoding byte 0 (Latin-1).
    /// AVFoundation reads encoding byte 0 as ISO 8859-1 per the ID3 spec,
    /// producing mojibake like "Âèòÿ ÀÊ" instead of "Витя АК".
    ///
    /// This method re-encodes the string back to Latin-1 bytes, then attempts
    /// to decode them as Windows-1251. It only applies the fix when the result
    /// looks like valid Cyrillic text and the original clearly doesn't.
    static func fixEncodingIfNeeded(_ string: String) -> String {
        // Quick check: if it's already valid (contains Cyrillic or only ASCII), skip
        if string.isEmpty { return string }
        if looksLikeCyrillic(string) { return string }

        // Check if the string has Latin-1 high bytes (0x80-0xFF range)
        // that suggest mis-decoded Cyrillic
        guard looksLikeMisdecodedCyrillic(string) else { return string }

        // Re-encode as Latin-1 to get the original raw bytes
        guard let latin1Data = string.data(using: .isoLatin1) else { return string }

        // Try Windows-1251 first (most common for Russian MP3 tags)
        let cp1251 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.windowsCyrillic.rawValue)
        ))
        if let decoded = String(data: latin1Data, encoding: cp1251),
           looksLikeCyrillic(decoded) {
            return decoded
        }

        // Try KOI8-R as fallback
        let koi8r = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.KOI8_R.rawValue)
        ))
        if let decoded = String(data: latin1Data, encoding: koi8r),
           looksLikeCyrillic(decoded) {
            return decoded
        }

        return string
    }

    /// Returns true if the string contains Cyrillic Unicode characters.
    private static func looksLikeCyrillic(_ string: String) -> Bool {
        string.unicodeScalars.contains { scalar in
            // Cyrillic block: U+0400..U+04FF
            (0x0400...0x04FF).contains(scalar.value)
        }
    }

    /// Returns true if the string looks like Cyrillic bytes misread as Latin-1.
    /// Windows-1251 Cyrillic letters (А-я) map to bytes 0xC0-0xFF,
    /// which in Latin-1 are characters like À, Á, Â, Ã, etc.
    private static func looksLikeMisdecodedCyrillic(_ string: String) -> Bool {
        var highByteCount = 0
        var totalCount = 0
        for scalar in string.unicodeScalars {
            totalCount += 1
            // Latin-1 supplement range where CP1251 Cyrillic letters land
            if (0x00C0...0x00FF).contains(scalar.value) ||
               (0x0080...0x00BF).contains(scalar.value) {
                highByteCount += 1
            }
        }
        // If a significant portion of the string is high-byte Latin-1, it's likely mis-decoded
        guard totalCount > 0 else { return false }
        let ratio = Double(highByteCount) / Double(totalCount)
        return highByteCount >= 2 && ratio >= 0.25
    }
}

struct TrackMetadata {
    var title: String = ""
    var artist: String = ""
    var album: String = ""
    var trackNumber: Int = 0
    var duration: TimeInterval = 0
}
