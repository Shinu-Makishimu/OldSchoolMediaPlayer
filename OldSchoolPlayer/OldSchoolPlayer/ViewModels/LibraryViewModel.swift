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

    // MARK: - Dependencies
    private let libraryService: LibraryService
    private let playerViewModel: PlayerViewModel
    private let modelContext: ModelContext

    private var allTracks: [Track] = []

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
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.message = "Select music folder(s) to add to your library"
        panel.prompt = "Add Folder"

        guard panel.runModal() == .OK else { return }

        for url in panel.urls {
            addFolderAt(url: url)
        }
    }

    func addFolderAt(url: URL) {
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

        Task { @MainActor in
            await libraryService.scanFolder(at: url, context: modelContext)
            refreshData()
        }
    }

    func removeFolder(_ folder: MusicFolder) {
        libraryService.removeFolder(folder, context: modelContext)
        refreshData()
    }

    func rescanLibrary() {
        Task { @MainActor in
            await libraryService.rescanAllFolders(context: modelContext)
            libraryService.verifyTracks(context: modelContext)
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
            }
            return sortAscending ? result == .orderedAscending : result == .orderedDescending
        }
    }

    // MARK: - Filtering

    private func applyFilters() {
        if searchText.isEmpty {
            filteredTracks = allTracks
        } else {
            let query = searchText.lowercased()
            filteredTracks = allTracks.filter { track in
                track.displayTitle.lowercased().contains(query) ||
                track.displayArtist.lowercased().contains(query) ||
                track.displayAlbum.lowercased().contains(query) ||
                track.fileName.lowercased().contains(query)
            }
        }
        applySort()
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

    // MARK: - Settings Persistence

    private func loadSettings() {
        let descriptor = FetchDescriptor<AppSettings>()
        if let settings = try? modelContext.fetch(descriptor).first {
            sortField = SortField(rawValue: settings.sortField) ?? .title
            sortAscending = settings.sortAscending
        }
    }

    private func saveSettings() {
        let descriptor = FetchDescriptor<AppSettings>()
        let settings: AppSettings
        if let existing = try? modelContext.fetch(descriptor).first {
            settings = existing
        } else {
            settings = AppSettings()
            modelContext.insert(settings)
        }
        settings.sortField = sortField.rawValue
        settings.sortAscending = sortAscending
        try? modelContext.save()
    }
}
