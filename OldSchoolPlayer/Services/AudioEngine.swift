import AVFoundation
import Foundation

enum PlaybackState: Equatable {
    case stopped
    case playing
    case paused
}

@Observable @MainActor
final class AudioEngine {
    // MARK: - Public State
    private(set) var playbackState: PlaybackState = .stopped
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var currentTrackPath: String?
    private(set) var audioLevel: Float = -160  // dB, -160 = silence

    var volume: Float = 0.7 {
        didSet {
            player?.volume = isMuted ? 0 : volume
        }
    }

    var isMuted: Bool = false {
        didSet {
            player?.volume = isMuted ? 0 : volume
        }
    }

    // MARK: - Callbacks
    var onTrackFinished: (() -> Void)?

    // MARK: - Private
    private var player: AVAudioPlayer?
    private var progressTimer: Timer?
    private let timerInterval: TimeInterval = 0.1
    @ObservationIgnored private var delegateProxy: AudioPlayerDelegateProxy!

    init() {
        delegateProxy = AudioPlayerDelegateProxy { [weak self] in
            guard let self else { return }
            self.playbackState = .stopped
            self.currentTime = 0
            self.audioLevel = -160
            self.stopProgressTimer()
            self.onTrackFinished?()
        }
    }

    // MARK: - Playback Controls

    func loadAndPlay(url: URL) {
        load(url: url, autoplay: true)
    }

    func load(url: URL, autoplay: Bool) {
        stop()

        guard FileManager.default.fileExists(atPath: url.path) else {
            Logger.log("File not found: \(url.path)", level: .error)
            return
        }

        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = isMuted ? 0 : volume
            player?.isMeteringEnabled = true
            player?.prepareToPlay()
            player?.delegate = delegateProxy
            duration = player?.duration ?? 0
            currentTrackPath = url.path
            if autoplay {
                player?.play()
                playbackState = .playing
                startProgressTimer()
                Logger.log("Playing: \(url.lastPathComponent)")
            } else {
                playbackState = .paused
                currentTime = 0
                audioLevel = -160
                Logger.log("Loaded track: \(url.lastPathComponent)")
            }
        } catch {
            Logger.log("Failed to load audio: \(error.localizedDescription)", level: .error)
            playbackState = .stopped
            currentTrackPath = nil
        }
    }

    func play() {
        guard let player, playbackState == .paused else { return }
        player.play()
        playbackState = .playing
        startProgressTimer()
    }

    func pause() {
        guard let player, playbackState == .playing else { return }
        player.pause()
        playbackState = .paused
        stopProgressTimer()
    }

    func stop() {
        player?.stop()
        player?.currentTime = 0
        playbackState = .stopped
        currentTime = 0
        audioLevel = -160
        stopProgressTimer()
    }

    func togglePlayPause() {
        switch playbackState {
        case .playing:
            pause()
        case .paused:
            play()
        case .stopped:
            break
        }
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        let clampedTime = min(max(time, 0), duration)
        player.currentTime = clampedTime
        currentTime = clampedTime
    }

    func seek(fraction: Double) {
        seek(to: duration * fraction)
    }

    // MARK: - Progress Timer

    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: timerInterval, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                self.currentTime = self.player?.currentTime ?? 0
                self.player?.updateMeters()
                self.audioLevel = self.player?.averagePower(forChannel: 0) ?? -160
            }
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

}

// MARK: - AVAudioPlayerDelegate Proxy

private final class AudioPlayerDelegateProxy: NSObject, AVAudioPlayerDelegate {
    let onFinish: () -> Void

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [self] in
            onFinish()
        }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Logger.log("Decode error: \(error?.localizedDescription ?? "unknown")", level: .error)
        DispatchQueue.main.async { [self] in
            onFinish()
        }
    }
}
