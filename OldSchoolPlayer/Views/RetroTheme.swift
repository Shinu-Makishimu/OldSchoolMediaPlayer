import SwiftUI

// MARK: - Retro Color Palette (Winamp-inspired)

enum RetroTheme {
    // Main backgrounds
    static let panelBackground = Color(red: 0.14, green: 0.14, blue: 0.16)
    static let panelBackgroundLight = Color(red: 0.18, green: 0.18, blue: 0.20)
    static let displayBackground = Color(red: 0.04, green: 0.06, blue: 0.04)
    static let displayBackgroundAlt = Color(red: 0.06, green: 0.08, blue: 0.10)

    // Accents
    static let accentGreen = Color(red: 0.0, green: 0.85, blue: 0.0)
    static let accentGreenDim = Color(red: 0.0, green: 0.45, blue: 0.0)
    static let accentAmber = Color(red: 0.95, green: 0.75, blue: 0.0)
    static let accentBlue = Color(red: 0.3, green: 0.5, blue: 0.85)
    static let accentRed = Color(red: 0.9, green: 0.2, blue: 0.2)

    // Text
    static let textPrimary = Color(red: 0.85, green: 0.85, blue: 0.85)
    static let textSecondary = Color(red: 0.55, green: 0.55, blue: 0.55)
    static let textHighlight = Color(red: 1.0, green: 1.0, blue: 1.0)

    // Borders & grooves
    static let borderLight = Color(red: 0.28, green: 0.28, blue: 0.30)
    static let borderDark = Color(red: 0.08, green: 0.08, blue: 0.10)
    static let groove = Color(red: 0.22, green: 0.22, blue: 0.24)

    // Selection
    static let selectionBackground = Color(red: 0.15, green: 0.22, blue: 0.35)
    static let selectionHighlight = Color(red: 0.20, green: 0.30, blue: 0.50)

    // Buttons
    static let buttonFace = Color(red: 0.22, green: 0.22, blue: 0.24)
    static let buttonHighlight = Color(red: 0.30, green: 0.30, blue: 0.32)
    static let buttonPressed = Color(red: 0.12, green: 0.12, blue: 0.14)

    // Fonts
    static let displayFont = Font.system(size: 11, weight: .bold, design: .monospaced)
    static let labelFont = Font.system(size: 10, weight: .medium, design: .monospaced)
    static let titleFont = Font.system(size: 12, weight: .bold, design: .monospaced)
    static let smallFont = Font.system(size: 9, weight: .regular, design: .monospaced)
    static let headerFont = Font.system(size: 10, weight: .bold, design: .monospaced)

    // Layout
    static let cornerRadius: CGFloat = 2
    static let panelPadding: CGFloat = 4
    static let controlSpacing: CGFloat = 3
    static let borderWidth: CGFloat = 1
}

// MARK: - Retro Panel Style

struct RetroPanelModifier: ViewModifier {
    var inset: Bool = false

    func body(content: Content) -> some View {
        content
            .background(inset ? RetroTheme.displayBackground : RetroTheme.panelBackground)
            .overlay(
                RoundedRectangle(cornerRadius: RetroTheme.cornerRadius)
                    .strokeBorder(
                        inset ? RetroTheme.borderDark : RetroTheme.borderLight,
                        lineWidth: RetroTheme.borderWidth
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: RetroTheme.cornerRadius))
    }
}

extension View {
    func retroPanel(inset: Bool = false) -> some View {
        modifier(RetroPanelModifier(inset: inset))
    }
}

// MARK: - Retro Button Style

struct RetroButtonStyle: ButtonStyle {
    var isActive: Bool = false
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(RetroTheme.labelFont)
            .foregroundColor(isActive ? RetroTheme.accentGreen : RetroTheme.textPrimary)
            .padding(.horizontal, compact ? 4 : 8)
            .padding(.vertical, compact ? 2 : 4)
            .background(
                configuration.isPressed
                    ? RetroTheme.buttonPressed
                    : (isActive ? RetroTheme.buttonFace.opacity(0.8) : RetroTheme.buttonFace)
            )
            .overlay(
                RoundedRectangle(cornerRadius: RetroTheme.cornerRadius)
                    .strokeBorder(
                        configuration.isPressed ? RetroTheme.borderDark : RetroTheme.borderLight,
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: RetroTheme.cornerRadius))
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
    }
}

// MARK: - Retro Slider (for seek bar and volume)

struct RetroSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var onEditingChanged: ((Bool) -> Void)?
    var trackHeight: CGFloat = 6
    var thumbSize: CGFloat = 12

    @State private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let fraction = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            let clampedFraction = min(max(fraction, 0), 1)
            let trackWidth = geo.size.width
            let thumbX = clampedFraction * (trackWidth - thumbSize) + thumbSize / 2

            ZStack(alignment: .leading) {
                // Track background
                RoundedRectangle(cornerRadius: 2)
                    .fill(RetroTheme.displayBackground)
                    .frame(height: trackHeight)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2)
                            .strokeBorder(RetroTheme.borderDark, lineWidth: 1)
                    )

                // Filled portion
                RoundedRectangle(cornerRadius: 2)
                    .fill(
                        LinearGradient(
                            colors: [RetroTheme.accentGreenDim, RetroTheme.accentGreen],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, thumbX), height: trackHeight)

                // Thumb
                Circle()
                    .fill(RetroTheme.buttonHighlight)
                    .frame(width: thumbSize, height: thumbSize)
                    .overlay(
                        Circle()
                            .strokeBorder(RetroTheme.borderLight, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
                    .position(x: thumbX, y: geo.size.height / 2)
            }
            .frame(height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !isDragging {
                            isDragging = true
                            onEditingChanged?(true)
                        }
                        let fraction = (drag.location.x - thumbSize / 2) / (trackWidth - thumbSize)
                        let clamped = min(max(fraction, 0), 1)
                        value = range.lowerBound + clamped * (range.upperBound - range.lowerBound)
                    }
                    .onEnded { _ in
                        isDragging = false
                        onEditingChanged?(false)
                    }
            )
        }
        .frame(height: max(trackHeight, thumbSize))
    }
}

// MARK: - Retro Toggle

struct RetroToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
        }
        .buttonStyle(RetroButtonStyle(isActive: configuration.isOn, compact: true))
    }
}
