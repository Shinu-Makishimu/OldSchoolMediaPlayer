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
    private(set) var isNetworkBuffered: Bool = false

    var volume: Float = 0.7 {
        didSet { applyVolume() }
    }

    var isMuted: Bool = false {
        didSet { applyVolume() }
    }

    // MARK: - Callbacks
    var onTrackFinished: (() -> Void)?

    // MARK: - Private — dual backend
    private var audioPlayer: AVAudioPlayer?       // local files
    private var streamPlayer: AVPlayer?            // network files (buffered)
    private var streamObserver: Any?               // KVO for AVPlayer finish
    private var progressTimer: Timer?
    private let timerInterval: TimeInterval = 0.1
    private static let networkBufferDuration: TimeInterval = 10  // seconds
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
        stop()

        guard FileManager.default.fileExists(atPath: url.path) else {
            Logger.log("File not found: \(url.path)", level: .error)
            return
        }

        currentTrackPath = url.path

        if Self.isNetworkVolume(url) {
            loadWithStreamPlayer(url: url)
        } else {
            loadWithAudioPlayer(url: url)
        }
    }

    func play() {
        guard playbackState == .paused else { return }
        if let audioPlayer {
            audioPlayer.play()
        } else if let streamPlayer {
            streamPlayer.play()
        } else {
            return
        }
        playbackState = .playing
        startProgressTimer()
    }

    func pause() {
        guard playbackState == .playing else { return }
        if let audioPlayer {
            audioPlayer.pause()
        } else if let streamPlayer {
            streamPlayer.pause()
        }
        playbackState = .paused
        stopProgressTimer()
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer?.currentTime = 0
        audioPlayer = nil

        if let observer = streamObserver {
            NotificationCenter.default.removeObserver(observer)
            streamObserver = nil
        }
        streamPlayer?.pause()
        streamPlayer = nil

        playbackState = .stopped
        currentTime = 0
        audioLevel = -160
        isNetworkBuffered = false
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
        let clampedTime = min(max(time, 0), duration)
        if let audioPlayer {
            audioPlayer.currentTime = clampedTime
        } else if let streamPlayer {
            streamPlayer.seek(to: CMTime(seconds: clampedTime, preferredTimescale: 600))
        }
        currentTime = clampedTime
    }

    func seek(fraction: Double) {
        seek(to: duration * fraction)
    }

    // MARK: - Local File Playback (AVAudioPlayer)

    private func loadWithAudioPlayer(url: URL) {
        do {
            let ap = try AVAudioPlayer(contentsOf: url)
            ap.volume = isMuted ? 0 : volume
            ap.isMeteringEnabled = true
            ap.prepareToPlay()
            ap.delegate = delegateProxy
            duration = ap.duration
            audioPlayer = ap
            isNetworkBuffered = false
            ap.play()
            playbackState = .playing
            startProgressTimer()
            Logger.log("Playing (local): \(url.lastPathComponent)")
        } catch {
            Logger.log("Failed to load audio: \(error.localizedDescription)", level: .error)
            playbackState = .stopped
            currentTrackPath = nil
        }
    }

    // MARK: - Network File Playback (AVPlayer with buffer)

    private func loadWithStreamPlayer(url: URL) {
        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = Self.networkBufferDuration

        let sp = AVPlayer(playerItem: item)
        sp.volume = isMuted ? 0 : volume
        streamPlayer = sp
        isNetworkBuffered = true

        // Observe track finish
        streamObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                self.playbackState = .stopped
                self.currentTime = 0
                self.audioLevel = -160
                self.stopProgressTimer()
                self.onTrackFinished?()
            }
        }

        // Get duration asynchronously
        Task {
            do {
                let dur = try await asset.load(.duration)
                let seconds = CMTimeGetSeconds(dur)
                if seconds.isFinite && seconds > 0 {
                    self.duration = seconds
                }
            } catch {
                Logger.log("Failed to load duration: \(error.localizedDescription)", level: .warning)
            }
        }

        sp.play()
        playbackState = .playing
        startProgressTimer()
        Logger.log("Playing (network, \(Int(Self.networkBufferDuration))s buffer): \(url.lastPathComponent)")
    }

    // MARK: - Progress Timer

    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: timerInterval, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                if let ap = self.audioPlayer {
                    self.currentTime = ap.currentTime
                    ap.updateMeters()
                    self.audioLevel = ap.averagePower(forChannel: 0)
                } else if let sp = self.streamPlayer {
                    let time = CMTimeGetSeconds(sp.currentTime())
                    self.currentTime = time.isFinite ? time : 0
                    // AVPlayer doesn't support metering — simulate from playback state
                    self.audioLevel = self.playbackState == .playing ? -20 : -160
                }
            }
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    // MARK: - Volume

    private func applyVolume() {
        let vol = isMuted ? Float(0) : volume
        audioPlayer?.volume = vol
        streamPlayer?.volume = vol
    }

    // MARK: - Network Volume Detection

    /// Detects if a file resides on a network-mounted volume (SMB, NFS, AFP, etc.)
    static func isNetworkVolume(_ url: URL) -> Bool {
        let path = url.path
        // Common network mount points on macOS
        if path.hasPrefix("/Volumes/") {
            var stat = statfs()
            if statfs(path, &stat) == 0 {
                let fsType = withUnsafePointer(to: &stat.f_fstypename) {
                    $0.withMemoryRebound(to: CChar.self, capacity: Int(MFSTYPENAMELEN)) {
                        String(cString: $0)
                    }
                }
                let networkTypes: Set<String> = ["smbfs", "nfs", "afpfs", "webdav", "cifs"]
                return networkTypes.contains(fsType)
            }
        }
        return false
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
