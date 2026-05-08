import Foundation
import SwiftData
import AVFoundation

@Observable @MainActor
final class PlayerViewModel {
    // MARK: - Public State
    private(set) var currentTrack: Track?
    private(set) var playbackState: PlaybackState = .stopped
    var playbackError: String?

    var currentTime: TimeInterval { audioEngine.currentTime }
    var duration: TimeInterval { audioEngine.duration }
    var audioLevel: Float { audioEngine.audioLevel }
    var progressFraction: Double {
        guard duration > 0 else { return 0 }
        return currentTime / duration
    }

    var volume: Float {
        get { audioEngine.volume }
        set { audioEngine.volume = newValue; saveSettings() }
    }

    var isMuted: Bool {
        get { audioEngine.isMuted }
        set { audioEngine.isMuted = newValue; saveSettings() }
    }

    var isShuffleEnabled: Bool = false {
        didSet {
            if isShuffleEnabled {
                reshuffleQueue()
            }
            saveSettings()
        }
    }

    var repeatMode: RepeatMode = .none {
        didSet { saveSettings() }
    }

    // MARK: - Queue
    private(set) var queue: [Track] = []
    private(set) var shuffledQueue: [Track] = []
    private(set) var currentIndex: Int = -1
    private(set) var playbackHistory: [Track] = []

    private var effectiveQueue: [Track] {
        isShuffleEnabled ? shuffledQueue : queue
    }

    // MARK: - Dependencies
    let audioEngine: AudioEngine
    private let modelContext: ModelContext
    private var cachedSettings: AppSettings?

    init(audioEngine: AudioEngine, modelContext: ModelContext) {
        self.audioEngine = audioEngine
        self.modelContext = modelContext

        audioEngine.onTrackFinished = { [weak self] in
            self?.handleTrackFinished()
        }

        loadSettings()
    }

    // MARK: - Queue Management

    func setQueue(tracks: [Track], startingAt index: Int = 0) {
        queue = tracks
        if isShuffleEnabled {
            reshuffleQueue(startingWith: index < tracks.count ? tracks[index] : nil)
            currentIndex = 0
        } else {
            currentIndex = index
        }

        if !effectiveQueue.isEmpty && currentIndex < effectiveQueue.count {
            playTrack(effectiveQueue[currentIndex])
        }
    }

    /// Appends tracks to the end of the current queue without interrupting playback.
    func appendToQueue(tracks: [Track]) {
        guard !tracks.isEmpty else { return }
        queue.append(contentsOf: tracks)
        if isShuffleEnabled {
            shuffledQueue.append(contentsOf: tracks.shuffled())
        }
        Logger.log("Appended \(tracks.count) tracks to queue")
    }

    /// Removes tracks with the given file paths from the queue.
    /// If the currently playing track is removed, stops playback.
    func removeTracks(filePaths: Set<String>) {
        guard !filePaths.isEmpty else { return }

        let currentFilePath = currentTrack?.filePath
        let wasPlayingRemoved = currentFilePath.map { filePaths.contains($0) } ?? false

        queue.removeAll { filePaths.contains($0.filePath) }
        shuffledQueue.removeAll { filePaths.contains($0.filePath) }

        if wasPlayingRemoved {
            stop()
            currentTrack = nil
            currentIndex = -1
        } else if let currentFilePath {
            currentIndex = effectiveQueue.firstIndex(where: { $0.filePath == currentFilePath }) ?? -1
        }

        Logger.log("Removed \(filePaths.count) tracks from queue. Queue size: \(queue.count)")
    }

    /// Moves tracks within the queue from source indices to a destination index.
    func moveTracksInQueue(fromOffsets source: IndexSet, toOffset destination: Int) {
        let currentFilePath = currentTrack?.filePath
        queue.move(fromOffsets: source, toOffset: destination)
        if let currentFilePath {
            currentIndex = queue.firstIndex(where: { $0.filePath == currentFilePath }) ?? -1
        }
        Logger.log("Reordered queue tracks")
    }

    /// Replaces the queue order with the given track list, preserving currentIndex.
    func reorderQueue(to newOrder: [Track]) {
        let currentFilePath = currentTrack?.filePath
        queue = newOrder
        if let currentFilePath {
            currentIndex = queue.firstIndex(where: { $0.filePath == currentFilePath }) ?? -1
        }
        Logger.log("Queue reordered to match view")
    }

    func playTrack(_ track: Track) {
        guard track.fileExists else {
            Logger.log("Track file missing: \(track.filePath)", level: .warning)
            playbackError = "File not found:\n\(track.displayTitle)\n\n\(track.filePath)"
            return
        }
        currentTrack = track
        audioEngine.loadAndPlay(url: track.fileURL)
        playbackState = .playing
        playbackHistory.append(track)
        savePlaybackStateForRelaunch()
    }

    // MARK: - Playback Controls

    func play() {
        if playbackState == .paused {
            audioEngine.play()
            playbackState = .playing
            savePlaybackStateForRelaunch()
        } else if playbackState == .stopped, let track = currentTrack {
            playTrack(track)
        }
    }

    func pause() {
        audioEngine.pause()
        playbackState = .paused
        savePlaybackStateForRelaunch()
    }

    func togglePlayPause() {
        switch playbackState {
        case .playing: pause()
        case .paused: play()
        case .stopped:
            if let track = currentTrack {
                playTrack(track)
            }
        }
    }

    func stop() {
        saveStoppedPlaybackStateForRelaunch()
        audioEngine.stop()
        playbackState = .stopped
    }

    func next() {
        guard !effectiveQueue.isEmpty else { return }

        switch repeatMode {
        case .one:
            if let track = currentTrack {
                playTrack(track)
            }
            return
        case .all:
            currentIndex = (currentIndex + 1) % effectiveQueue.count
        case .none:
            currentIndex += 1
            if currentIndex >= effectiveQueue.count {
                stop()
                currentIndex = effectiveQueue.count - 1
                return
            }
        }

        if currentIndex < effectiveQueue.count {
            playTrack(effectiveQueue[currentIndex])
        }
    }

    func previous() {
        // If we're more than 3 seconds in, restart current track
        if currentTime > 3 {
            seek(to: 0)
            return
        }

        guard !effectiveQueue.isEmpty else { return }

        if currentIndex > 0 {
            currentIndex -= 1
        } else if repeatMode == .all {
            currentIndex = effectiveQueue.count - 1
        } else {
            seek(to: 0)
            return
        }

        if currentIndex < effectiveQueue.count {
            playTrack(effectiveQueue[currentIndex])
        }
    }

    func seek(to time: TimeInterval) {
        audioEngine.seek(to: time)
        savePlaybackStateForRelaunch()
    }

    func seek(fraction: Double) {
        audioEngine.seek(fraction: fraction)
        savePlaybackStateForRelaunch()
    }

    func toggleShuffle() {
        isShuffleEnabled.toggle()
    }

    func cycleRepeatMode() {
        repeatMode = repeatMode.next()
    }

    func toggleMute() {
        isMuted.toggle()
    }

    // MARK: - Shuffle

    private func reshuffleQueue(startingWith track: Track? = nil) {
        var shuffled = queue.shuffled()
        if let track, let idx = shuffled.firstIndex(where: { $0.filePath == track.filePath }) {
            shuffled.remove(at: idx)
            shuffled.insert(track, at: 0)
        }
        shuffledQueue = shuffled
    }

    // MARK: - Track Finished

    private func handleTrackFinished() {
        switch repeatMode {
        case .one:
            if let track = currentTrack {
                playTrack(track)
            }
        case .all:
            currentIndex = (currentIndex + 1) % effectiveQueue.count
            if currentIndex < effectiveQueue.count {
                playTrack(effectiveQueue[currentIndex])
            }
        case .none:
            currentIndex += 1
            if currentIndex < effectiveQueue.count {
                playTrack(effectiveQueue[currentIndex])
            } else {
                playbackState = .stopped
                currentTrack = nil
            }
        }
    }

    // MARK: - Persistence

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
        audioEngine.volume = settings.volume
        audioEngine.isMuted = settings.isMuted
        isShuffleEnabled = settings.isShuffleEnabled
        repeatMode = RepeatMode(rawValue: settings.repeatMode) ?? .none
    }

    func saveSettings() {
        let settings = getOrCreateSettings()
        settings.volume = audioEngine.volume
        settings.isMuted = audioEngine.isMuted
        settings.isShuffleEnabled = isShuffleEnabled
        settings.repeatMode = repeatMode.rawValue
        try? modelContext.save()
    }

    private func savePlaybackStateForRelaunch() {
        let settings = getOrCreateSettings()
        settings.lastPlayedTrackPath = currentTrack?.filePath
        settings.lastPlaybackPosition = currentTime
        try? modelContext.save()
    }

    private func saveStoppedPlaybackStateForRelaunch() {
        let settings = getOrCreateSettings()
        settings.lastPlayedTrackPath = currentTrack?.filePath
        settings.lastPlaybackPosition = 0
        try? modelContext.save()
    }

    func persistPlaybackStateForRelaunch() {
        savePlaybackStateForRelaunch()
    }

    func restoreLastPlayed() {
        let settings = getOrCreateSettings()
        guard let path = settings.lastPlayedTrackPath else { return }

        let trackDescriptor = FetchDescriptor<Track>(
            predicate: #Predicate { $0.filePath == path }
        )
        if let track = try? modelContext.fetch(trackDescriptor).first {
            currentTrack = track
            audioEngine.load(url: track.fileURL, autoplay: false)
            if settings.lastPlaybackPosition > 0 {
                audioEngine.seek(to: settings.lastPlaybackPosition)
            }
            playbackState = .paused
        }
    }

    // MARK: - Formatted Time

    var formattedCurrentTime: String {
        formatTime(currentTime)
    }

    var formattedDuration: String {
        formatTime(duration)
    }

    private func formatTime(_ time: TimeInterval) -> String {
        guard time.isFinite && time >= 0 else { return "0:00" }
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
