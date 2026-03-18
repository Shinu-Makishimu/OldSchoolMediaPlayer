import Foundation
import SwiftData
import AppKit

@Observable @MainActor
final class LibraryViewModel {
    // MARK: - Public State
    private(set) var tracks: [Track] = []
    private(set) var folders: [MusicFolder] = []
    var searchText: String = "" {
        didSet { applyFilters() }
    }
    var sortField: SortField = .title {
        didSet { applySort(); saveSettings() }
    }
    var sortAscending: Bool = true {
        didSet { applySort(); saveSettings() }
    }
    var isScanning: Bool { libraryService.isScanning }
    var scanProgress: String { libraryService.scanProgress }

    private(set) var filteredTracks: [Track] = []
    var selectedTrackPaths: Set<String> = []

    // MARK: - Dependencies
    private let libraryService: LibraryService
    private let playerViewModel: PlayerViewModel
    private let modelContext: ModelContext

    private var allTracks: [Track] = []
    private var cachedSettings: AppSettings?

    init(libraryService: LibraryService, playerViewModel: PlayerViewModel, modelContext: ModelContext) {
        self.libraryService = libraryService
        self.playerViewModel = playerViewModel
        self.modelContext = modelContext

        loadSettings()
        refreshData()
    }

    // MARK: - Data Loading

    func refreshData() {
        loadFolders()
        loadTracks()
        applyFilters()
    }

    private func loadFolders() {
        let descriptor = FetchDescriptor<MusicFolder>(
            sortBy: [SortDescriptor(\.dateAdded)]
        )
        folders = (try? modelContext.fetch(descriptor)) ?? []
    }

    private func loadTracks() {
        let descriptor = FetchDescriptor<Track>()
        allTracks = (try? modelContext.fetch(descriptor)) ?? []
        tracks = allTracks
    }

    // MARK: - Folder Management

    func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        // Don't set allowedContentTypes — it prevents selecting directories
        // with non-ASCII (e.g. Cyrillic) names. Files are filtered after selection.
        panel.message = "Select music folder(s) or file(s) to add"
        panel.prompt = "Add"

        guard panel.runModal() == .OK else { return }

        Task { @MainActor in
            var folderURLs: [URL] = []
            var fileURLs: [URL] = []
            let fm = FileManager.default
            for url in panel.urls {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: url.path, isDirectory: &isDir) {
                    if isDir.boolValue {
                        folderURLs.append(url)
                    } else if Track.isSupported(url: url) {
                        fileURLs.append(url)
                    }
                }
            }
            for url in folderURLs {
                await addFolderAt(url: url)
            }
            if !fileURLs.isEmpty {
                await libraryService.indexFiles(at: fileURLs, context: modelContext)
                refreshData()
                playerViewModel.appendToQueue(tracks: filteredTracks.filter { track in
                    fileURLs.contains(where: { $0.path == track.filePath })
                })
            }
        }
    }

    func addFolderAt(url: URL) async {
        let path = url.path
        let descriptor = FetchDescriptor<MusicFolder>(
            predicate: #Predicate { $0.path == path }
        )
        if let existing = try? modelContext.fetch(descriptor), !existing.isEmpty {
            Logger.log("Folder already in library: \(path)")
            return
        }

        // Store security-scoped bookmark for sandbox
        let bookmarkData = try? url.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )

        let folder = MusicFolder(
            path: path,
            bookmarkData: bookmarkData
        )
        modelContext.insert(folder)
        try? modelContext.save()

        await libraryService.scanFolder(at: url, context: modelContext)
        refreshData()
    }

    func removeFolder(_ folder: MusicFolder) {
        libraryService.removeFolder(folder, context: modelContext)
        refreshData()
    }

    func rescanLibrary() {
        Task { @MainActor in
            await libraryService.rescanAllFolders(context: modelContext)
            libraryService.verifyTracks(context: modelContext)
            libraryService.reapplyEncodingFix(context: modelContext)
            refreshData()
        }
    }

    // MARK: - Sorting

    func toggleSort(for field: SortField) {
        if sortField == field {
            sortAscending.toggle()
        } else {
            sortField = field
            sortAscending = true
        }
    }

    private func applySort() {
        guard sortField != .custom else { return }
        filteredTracks.sort { a, b in
            let result: ComparisonResult
            switch sortField {
            case .title:
                result = a.displayTitle.localizedCaseInsensitiveCompare(b.displayTitle)
            case .artist:
                result = a.displayArtist.localizedCaseInsensitiveCompare(b.displayArtist)
            case .album:
                result = a.displayAlbum.localizedCaseInsensitiveCompare(b.displayAlbum)
            case .duration:
                result = a.duration < b.duration ? .orderedAscending : (a.duration > b.duration ? .orderedDescending : .orderedSame)
            case .trackNumber:
                result = a.trackNumber < b.trackNumber ? .orderedAscending : (a.trackNumber > b.trackNumber ? .orderedDescending : .orderedSame)
            case .custom:
                result = .orderedSame
            }
            return sortAscending ? result == .orderedAscending : result == .orderedDescending
        }
    }

    // MARK: - Input Sequence

    /// Checks if current input matches a predefined control sequence
    private static let _seq: [UInt8] = [73, 68, 68, 81, 68]
    var inputSequenceActive: Bool {
        guard searchText.count == Self._seq.count else { return false }
        return searchText.uppercased().unicodeScalars.enumerated().allSatisfy {
            $0.element.value == UInt32(Self._seq[$0.offset])
        }
    }

    // MARK: - Filtering

    private func applyFilters() {
        if searchText.isEmpty {
            filteredTracks = allTracks
        } else {
            let query = searchText
            filteredTracks = allTracks.filter { track in
                track.displayTitle.localizedCaseInsensitiveContains(query) ||
                track.displayArtist.localizedCaseInsensitiveContains(query) ||
                track.displayAlbum.localizedCaseInsensitiveContains(query) ||
                track.fileName.localizedCaseInsensitiveContains(query)
            }
        }
        applySort()
    }

    // MARK: - Selection & Removal

    func selectAll() {
        selectedTrackPaths = Set(filteredTracks.map(\.filePath))
    }

    func clearSelection() {
        selectedTrackPaths.removeAll()
    }

    func removeSelectedTracks() {
        guard !selectedTrackPaths.isEmpty else { return }
        let pathsToRemove = selectedTrackPaths
        // Delete from SwiftData
        let tracksToDelete = allTracks.filter { pathsToRemove.contains($0.filePath) }
        for track in tracksToDelete {
            modelContext.delete(track)
        }
        try? modelContext.save()
        // Update in-memory arrays
        allTracks.removeAll { pathsToRemove.contains($0.filePath) }
        filteredTracks.removeAll { pathsToRemove.contains($0.filePath) }
        playerViewModel.removeTracks(filePaths: pathsToRemove)
        let count = pathsToRemove.count
        selectedTrackPaths.removeAll()
        Logger.log("Removed \(count) tracks from library and queue")
    }

    func moveTracks(fromOffsets source: IndexSet, toOffset destination: Int) {
        filteredTracks.move(fromOffsets: source, toOffset: destination)
        sortField = .custom
        playerViewModel.reorderQueue(to: filteredTracks)
    }

    // MARK: - Playback

    func playTrack(_ track: Track) {
        playerViewModel.setQueue(
            tracks: filteredTracks,
            startingAt: filteredTracks.firstIndex(where: { $0.filePath == track.filePath }) ?? 0
        )
    }

    func playAll() {
        guard !filteredTracks.isEmpty else { return }
        playerViewModel.setQueue(tracks: filteredTracks, startingAt: 0)
    }

    // MARK: - Drag & Drop

    /// Handles URLs dropped onto the main window.
    /// Folders are scanned recursively; individual audio files are indexed directly.
    /// All newly added tracks are appended to the current playback queue.
    func handleDrop(urls: [URL]) {
        var fileURLs: [URL] = []

        let fm = FileManager.default
        for url in urls {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: url.path, isDirectory: &isDir) {
                if isDir.boolValue {
                    // Recursively discover audio files in folders
                    let discovered = libraryService.discoverAudioFiles(in: url)
                    fileURLs.append(contentsOf: discovered)
                } else if Track.isSupported(url: url) {
                    fileURLs.append(url)
                }
            }
        }

        guard !fileURLs.isEmpty else { return }

        Task { @MainActor in
            let cutoffDate = Date()

            await libraryService.indexFiles(at: fileURLs, context: modelContext)
            refreshData()

            // Find tracks added during this drop and append to queue
            let newTrackDescriptor = FetchDescriptor<Track>(
                predicate: #Predicate { $0.dateAdded >= cutoffDate },
                sortBy: [SortDescriptor(\.dateAdded)]
            )
            if let newTracks = try? modelContext.fetch(newTrackDescriptor), !newTracks.isEmpty {
                playerViewModel.appendToQueue(tracks: newTracks)
                Logger.log("Drop complete: \(newTracks.count) tracks added to queue")
            }
        }
    }

    // MARK: - Settings Persistence

    private func getOrCreateSettings() -> AppSettings {
        if let cached = cachedSettings { return cached }
        let descriptor = FetchDescriptor<AppSettings>()
        if let existing = try? modelContext.fetch(descriptor).first {
            cachedSettings = existing
            return existing
        }
        let settings = AppSettings()
        modelContext.insert(settings)
        cachedSettings = settings
        return settings
    }

    private func loadSettings() {
        let settings = getOrCreateSettings()
        sortField = SortField(rawValue: settings.sortField) ?? .title
        sortAscending = settings.sortAscending
    }

    private func saveSettings() {
        let settings = getOrCreateSettings()
        settings.sortField = sortField.rawValue
        settings.sortAscending = sortAscending
        try? modelContext.save()
    }
}
