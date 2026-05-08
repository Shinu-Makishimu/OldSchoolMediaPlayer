import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct MainWindowView: View {
    @Environment(PlayerViewModel.self) private var player
    @Environment(LibraryViewModel.self) private var library
    @State private var isDropTargeted = false
    @State private var keyMonitor: Any?

    var body: some View {
        VStack(spacing: 0) {
            // Title bar area
            TitleBarView()

            // Player display
            PlayerDisplayView()
                .padding(.horizontal, RetroTheme.panelPadding)
                .padding(.top, 2)

            // Transport controls
            TransportControlsView()
                .padding(.horizontal, RetroTheme.panelPadding)
                .padding(.top, 4)

            // Divider
            RetroGroove()
                .padding(.vertical, 4)

            // Track list
            TrackListView()
                .padding(.horizontal, RetroTheme.panelPadding)
                .padding(.bottom, RetroTheme.panelPadding)

            // Status bar
            StatusBarView()
        }
        .background(RetroTheme.panelBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 2)
                .strokeBorder(RetroTheme.accentGreen, lineWidth: 2)
                .opacity(isDropTargeted ? 1 : 0)
                .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDropProviders(providers)
            return true
        }
        .frame(minWidth: 460, minHeight: 560)
        .background(WindowConfigurator())
        .onAppear {
            player.restoreLastPlayed()
            installKeyMonitorIfNeeded()
        }
        .onDisappear {
            removeKeyMonitor()
        }
        .alert(
            "File Not Available",
            isPresented: Binding(
                get: { player.playbackError != nil },
                set: { if !$0 { player.playbackError = nil } }
            )
        ) {
            Button("OK") {
                player.playbackError = nil
            }
        } message: {
            if let error = player.playbackError {
                Text(error)
            }
        }
    }

    private func handleDropProviders(_ providers: [NSItemProvider]) {
        Task { @MainActor in
            var urls: [URL] = []
            for provider in providers {
                if let data = try? await provider.loadItem(
                    forTypeIdentifier: UTType.fileURL.identifier
                ) as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    urls.append(url)
                }
            }
            if !urls.isEmpty {
                library.handleDrop(urls: urls)
            }
        }
    }

    private func installKeyMonitorIfNeeded() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .systemDefined]) { event in
            switch event.type {
            case .keyDown:
                if shouldIgnoreKeyDownTransportShortcut(for: event) {
                    return event
                }
                switch event.keyCode {
                case 98:
                    player.previous()
                    return nil
                case 100:
                    player.togglePlayPause()
                    return nil
                case 101:
                    player.next()
                    return nil
                case 49:
                    player.togglePlayPause()
                    return nil
                default:
                    return event
                }

            case .systemDefined:
                guard event.subtype.rawValue == 8 else { return event } // media key event
                let data = UInt32(bitPattern: Int32(event.data1))
                let keyType = Int((data & 0xFFFF0000) >> 16)
                let keyFlags = Int(data & 0x0000FFFF)
                let keyState = (keyFlags & 0xFF00) >> 8
                // Handle key press/repeat states and ignore key-up only.
                guard keyState != 0x0B else { return event }

                switch keyType {
                case 16: // play/pause media key
                    player.togglePlayPause()
                    return nil
                case 17, 19: // next or fast media key
                    player.next()
                    return nil
                case 18, 20: // previous or rewind media key
                    player.previous()
                    return nil
                default:
                    return event
                }

            default:
                return event
            }
        }
    }

    private func removeKeyMonitor() {
        guard let keyMonitor else { return }
        NSEvent.removeMonitor(keyMonitor)
        self.keyMonitor = nil
    }

    private func shouldIgnoreKeyDownTransportShortcut(for event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty else {
            return true
        }

        // Avoid hijacking typing contexts (e.g. search field).
        if let firstResponder = NSApp.keyWindow?.firstResponder, firstResponder is NSTextView {
            return true
        }
        return false
    }
}

// MARK: - Title Bar

struct TitleBarView: View {
    @State private var isHoveringClose = false
    @State private var isHoveringMinimize = false
    @State private var isHoveringZoom = false

    var body: some View {
        HStack(spacing: 0) {
            // Window control buttons
            HStack(spacing: 6) {
                WindowButton(color: Color(red: 0.9, green: 0.3, blue: 0.3), symbol: "xmark", isHovering: $isHoveringClose) {
                    NSApplication.shared.keyWindow?.close()
                }
                WindowButton(color: Color(red: 0.9, green: 0.7, blue: 0.2), symbol: "minus", isHovering: $isHoveringMinimize) {
                    NSApplication.shared.keyWindow?.miniaturize(nil)
                }
                WindowButton(color: Color(red: 0.3, green: 0.75, blue: 0.3), symbol: "arrow.up.left.and.arrow.down.right", isHovering: $isHoveringZoom) {
                    NSApplication.shared.keyWindow?.zoom(nil)
                }
            }
            .padding(.leading, 8)

            Spacer()

            Text("OLDSCHOOL PLAYER")
                .font(RetroTheme.titleFont)
                .foregroundColor(RetroTheme.accentGreen)
                .tracking(2)

            Spacer()

            Text("v1.8")
                .font(RetroTheme.smallFont)
                .foregroundColor(RetroTheme.textSecondary)
                .padding(.trailing, 8)
        }
        .padding(.vertical, 6)
        .background(WindowDragArea())
        .background(
            LinearGradient(
                colors: [
                    RetroTheme.panelBackground,
                    RetroTheme.panelBackgroundLight,
                    RetroTheme.panelBackground,
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(RetroTheme.borderLight),
            alignment: .bottom
        )
    }
}

struct WindowButton: View {
    let color: Color
    let symbol: String
    @Binding var isHovering: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 12, height: 12)
                if isHovering {
                    Image(systemName: symbol)
                        .font(.system(size: 6, weight: .bold))
                        .foregroundColor(.black.opacity(0.7))
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = DraggableView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

final class DraggableView: NSView {
    override public func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.standardWindowButton(.closeButton)?.isHidden = true
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
            window.isMovableByWindowBackground = false
            window.styleMask.insert(.fullSizeContentView)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Player Display (Now Playing + Seek + Volume)

struct PlayerDisplayView: View {
    @Environment(PlayerViewModel.self) private var player

    var body: some View {
        VStack(spacing: 4) {
            // Now playing info
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.currentTrack?.displayTitle ?? "No Track Loaded")
                        .font(RetroTheme.displayFont)
                        .foregroundColor(RetroTheme.accentGreen)
                        .lineLimit(1)

                    Text(player.currentTrack?.displayArtist ?? "---")
                        .font(RetroTheme.smallFont)
                        .foregroundColor(RetroTheme.accentGreenDim)
                        .lineLimit(1)
                }

                Spacer()

                // Time display
                HStack(spacing: 2) {
                    Text(player.formattedCurrentTime)
                        .font(RetroTheme.displayFont)
                        .foregroundColor(RetroTheme.accentGreen)
                        .monospacedDigit()

                    Text("/")
                        .font(RetroTheme.smallFont)
                        .foregroundColor(RetroTheme.accentGreenDim)

                    Text(player.formattedDuration)
                        .font(RetroTheme.displayFont)
                        .foregroundColor(RetroTheme.accentGreenDim)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .retroPanel(inset: true)

            // Seek bar
            HStack(spacing: 6) {
                RetroSlider(
                    value: Binding(
                        get: { player.progressFraction },
                        set: { player.seek(fraction: $0) }
                    ),
                    trackHeight: 8,
                    thumbSize: 14
                )
                .accessibilityIdentifier("seek-slider")
            }
            .padding(.horizontal, 2)

            // Volume + playback mode strip
            HStack(spacing: 8) {
                // Volume
                HStack(spacing: 4) {
                    Button {
                        player.toggleMute()
                    } label: {
                        Image(systemName: player.isMuted ? "speaker.slash.fill" : volumeIcon)
                            .font(.system(size: 10))
                            .foregroundColor(player.isMuted ? RetroTheme.accentRed : RetroTheme.textSecondary)
                            .frame(width: 16)
                    }
                    .buttonStyle(.plain)

                    RetroSlider(
                        value: Binding(
                            get: { Double(player.volume) },
                            set: { player.volume = Float($0) }
                        ),
                        trackHeight: 4,
                        thumbSize: 10
                    )
                    .accessibilityIdentifier("volume-slider")
                    .frame(width: 80)

                    Text("\(Int(player.volume * 100))%")
                        .font(RetroTheme.smallFont)
                        .foregroundColor(RetroTheme.textSecondary)
                        .frame(width: 30, alignment: .trailing)
                }

                Spacer()

                // Playback modes
                HStack(spacing: 4) {
                    Button {
                        player.toggleShuffle()
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "shuffle")
                                .font(.system(size: 9))
                            Text("SHF")
                                .font(RetroTheme.smallFont)
                        }
                    }
                    .buttonStyle(RetroButtonStyle(isActive: player.isShuffleEnabled, compact: true))

                    Button {
                        player.cycleRepeatMode()
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: player.repeatMode.systemImage)
                                .font(.system(size: 9))
                            Text("RPT:\(player.repeatMode.label.uppercased())")
                                .font(RetroTheme.smallFont)
                        }
                    }
                    .buttonStyle(RetroButtonStyle(isActive: player.repeatMode != .none, compact: true))
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private var volumeIcon: String {
        if player.volume == 0 { return "speaker.fill" }
        if player.volume < 0.33 { return "speaker.wave.1.fill" }
        if player.volume < 0.66 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }
}

// MARK: - Transport Controls

struct TransportControlsView: View {
    @Environment(PlayerViewModel.self) private var player

    var body: some View {
        HStack(spacing: 0) {
            // Left group: PREV + STOP
            HStack(spacing: RetroTheme.controlSpacing) {
                TransportButton(icon: "backward.end.fill", label: "PREV") {
                    player.previous()
                }
                TransportButton(icon: "stop.fill", label: "STOP") {
                    player.stop()
                }
            }

            Spacer(minLength: 6)

            // Center: Spectrum Visualizer
            SpectrumVisualizerView()
                .frame(maxWidth: .infinity)
                .frame(height: 36)

            Spacer(minLength: 6)

            // Right group: PLAY/PAUSE + NEXT
            HStack(spacing: RetroTheme.controlSpacing) {
                TransportButton(
                    icon: player.playbackState == .playing ? "pause.fill" : "play.fill",
                    label: player.playbackState == .playing ? "PAUSE" : "PLAY",
                    isHighlighted: player.playbackState == .playing
                ) {
                    player.togglePlayPause()
                }
                TransportButton(icon: "forward.end.fill", label: "NEXT") {
                    player.next()
                }
            }
        }
    }
}

// MARK: - Spectrum Visualizer

struct SpectrumVisualizerView: View {
    @Environment(PlayerViewModel.self) private var player
    @Environment(LibraryViewModel.self) private var library

    private static let barCount = 16
    private static let maxBarHeight: CGFloat = 30
    // Pre-computed center biases — avoids recalculating every 100ms
    private static let centerBiases: [CGFloat] = {
        let count = CGFloat(barCount)
        let half = count / 2.0
        return (0..<barCount).map { i in
            let offset = abs(CGFloat(i) - half) / half
            return 1.0 - offset * 0.3
        }
    }()

    // Override patterns — encoded as relative bar heights (0.0–1.0)
    // 4 bars per glyph × 4 glyphs = 16 bars
    // Glyph shapes: column-based encoding for block letters
    private static let _glyphFrames: [[CGFloat]] = [
        // Frame 0 — primary shape
        [1, 0.6, 0.6, 1,  1, 0.5, 0.5, 1,  1, 0.5, 0.5, 1,  1, 0.4, 0.4, 1],
        // Frame 1 — pulse variation
        [0.9, 0.7, 0.7, 0.9,  0.9, 0.6, 0.6, 0.9,  0.9, 0.6, 0.6, 0.9,  0.9, 0.5, 0.5, 0.9],
        // Frame 2 — energy burst
        [1, 0.5, 0.5, 1,  1, 0.4, 0.4, 1,  1, 0.4, 0.4, 1,  1, 0.3, 0.3, 1],
        // Frame 3 — breathing
        [0.8, 0.65, 0.65, 0.8,  0.8, 0.55, 0.55, 0.8,  0.8, 0.55, 0.55, 0.8,  0.8, 0.45, 0.45, 0.8],
    ]
    @State private var _frameIndex = 0
    @State private var _overrideTimer: Timer?

    @State private var barHeights: [CGFloat] = Array(repeating: 0, count: barCount)
    @State private var peakHeights: [CGFloat] = Array(repeating: 0, count: barCount)

    var body: some View {
        GeometryReader { geo in
            let barWidth = max(2, (geo.size.width - CGFloat(Self.barCount - 1) * 2) / CGFloat(Self.barCount))
            let availableHeight = geo.size.height - 2

            HStack(spacing: 2) {
                ForEach(0..<Self.barCount, id: \.self) { index in
                    SpectrumBar(
                        barHeight: barHeights[index],
                        peakHeight: peakHeights[index],
                        availableHeight: availableHeight,
                        barWidth: barWidth
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .retroPanel(inset: true)
        .onChange(of: player.audioLevel) { _, newLevel in
            if !library.inputSequenceActive {
                updateBars(level: newLevel)
            }
        }
        .onChange(of: player.playbackState) { _, newState in
            if newState == .stopped && !library.inputSequenceActive {
                withAnimation(.easeOut(duration: 0.3)) {
                    barHeights = Array(repeating: 0, count: Self.barCount)
                    peakHeights = Array(repeating: 0, count: Self.barCount)
                }
            }
        }
        .onChange(of: library.inputSequenceActive) { _, active in
            if active {
                startOverrideAnimation()
            } else {
                stopOverrideAnimation()
            }
        }
    }

    // MARK: - Override Animation

    private func startOverrideAnimation() {
        _frameIndex = 0
        applyOverrideFrame()
        _overrideTimer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { _ in
            MainActor.assumeIsolated {
                _frameIndex = (_frameIndex + 1) % Self._glyphFrames.count
                applyOverrideFrame()
            }
        }
    }

    private func stopOverrideAnimation() {
        _overrideTimer?.invalidate()
        _overrideTimer = nil
        withAnimation(.easeOut(duration: 0.3)) {
            barHeights = Array(repeating: 0, count: Self.barCount)
            peakHeights = Array(repeating: 0, count: Self.barCount)
        }
    }

    private func applyOverrideFrame() {
        let frame = Self._glyphFrames[_frameIndex]
        var newBars = [CGFloat](repeating: 0, count: Self.barCount)
        var newPeaks = [CGFloat](repeating: 0, count: Self.barCount)
        for i in 0..<Self.barCount {
            let jitter = CGFloat.random(in: -0.03...0.03)
            newBars[i] = (frame[i] + jitter) * Self.maxBarHeight
            newPeaks[i] = frame[i] * Self.maxBarHeight
        }
        withAnimation(.easeOut(duration: 0.12)) {
            barHeights = newBars
            peakHeights = newPeaks
        }
    }

    // MARK: - Normal Bars

    private func updateBars(level: Float) {
        guard player.playbackState == .playing else { return }

        let normalized = CGFloat(max(0, min(1, (level + 50) / 50)))

        // Compute new bar and peak heights in local arrays, then assign once
        var newBars = barHeights
        var newPeaks = peakHeights
        for i in 0..<Self.barCount {
            let variation = CGFloat.random(in: 0.4...1.0)
            let target = normalized * Self.maxBarHeight * variation * Self.centerBiases[i]
            newBars[i] = target
            // Peak hold: update peaks in the same pass
            if target > newPeaks[i] {
                newPeaks[i] = target
            } else {
                newPeaks[i] = max(0, newPeaks[i] - 0.5)
            }
        }
        withAnimation(.easeOut(duration: 0.08)) {
            barHeights = newBars
            peakHeights = newPeaks
        }
    }
}

/// Individual bar — extracted as Equatable struct so SwiftUI can skip
/// re-rendering bars whose values haven't changed.
private struct SpectrumBar: View, Equatable {
    let barHeight: CGFloat
    let peakHeight: CGFloat
    let availableHeight: CGFloat
    let barWidth: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            peakIndicator
            barRectangle
        }
        .frame(width: barWidth, height: availableHeight)
    }

    private var peakIndicator: some View {
        let peakOffset = -(peakHeight - barHeight)
        let visible = peakHeight > 1
        return Rectangle()
            .fill(peakColor)
            .frame(width: barWidth, height: 2)
            .offset(y: peakOffset)
            .opacity(visible ? 1 : 0)
    }

    private var barRectangle: some View {
        Rectangle()
            .fill(barGradient)
            .frame(width: barWidth, height: max(0, barHeight))
    }

    private var peakColor: Color {
        let fraction = peakHeight / max(availableHeight, 1)
        if fraction > 0.85 { return RetroTheme.accentRed }
        if fraction > 0.65 { return RetroTheme.accentAmber }
        return RetroTheme.accentGreen
    }

    private var barGradient: LinearGradient {
        let fraction = barHeight / max(availableHeight, 1)
        let midColor = fraction > 0.6 ? RetroTheme.accentAmber : RetroTheme.accentGreen
        let topColor = fraction > 0.85 ? RetroTheme.accentRed : RetroTheme.accentAmber
        return LinearGradient(
            colors: [RetroTheme.accentGreen, midColor, topColor],
            startPoint: .bottom,
            endPoint: .top
        )
    }
}

struct TransportButton: View {
    let icon: String
    let label: String
    var isHighlighted: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .frame(width: 20, height: 16)
                Text(label)
                    .font(RetroTheme.smallFont)
            }
            .foregroundColor(isHighlighted ? RetroTheme.accentGreen : RetroTheme.textPrimary)
            .frame(width: 52, height: 36)
        }
        .buttonStyle(RetroButtonStyle())
    }
}

// MARK: - Retro Groove Divider

struct RetroGroove: View {
    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(RetroTheme.borderDark)
                .frame(height: 1)
            Rectangle()
                .fill(RetroTheme.borderLight)
                .frame(height: 1)
        }
        .padding(.horizontal, RetroTheme.panelPadding)
    }
}

// MARK: - Status Bar

struct StatusBarView: View {
    @Environment(PlayerViewModel.self) private var player
    @Environment(LibraryViewModel.self) private var library

    var body: some View {
        HStack(spacing: 8) {
            // Playback state indicator
            HStack(spacing: 4) {
                Circle()
                    .fill(stateColor)
                    .frame(width: 6, height: 6)
                Text(stateText)
                    .font(RetroTheme.smallFont)
                    .foregroundColor(RetroTheme.textSecondary)
            }

            Spacer()

            if library.isScanning {
                Text(library.scanProgress)
                    .font(RetroTheme.smallFont)
                    .foregroundColor(RetroTheme.accentAmber)
                    .lineLimit(1)
            } else {
                Text("\(library.filteredTracks.count) tracks")
                    .font(RetroTheme.smallFont)
                    .foregroundColor(RetroTheme.textSecondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RetroTheme.panelBackground)
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(RetroTheme.borderDark),
            alignment: .top
        )
    }

    private var stateColor: Color {
        switch player.playbackState {
        case .playing: return RetroTheme.accentGreen
        case .paused: return RetroTheme.accentAmber
        case .stopped: return RetroTheme.textSecondary
        }
    }

    private var stateText: String {
        switch player.playbackState {
        case .playing: return "PLAYING"
        case .paused: return "PAUSED"
        case .stopped: return "STOPPED"
        }
    }
}
