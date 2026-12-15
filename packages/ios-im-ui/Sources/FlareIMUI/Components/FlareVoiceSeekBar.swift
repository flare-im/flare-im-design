import SwiftUI

/// Preview a recording without changing transport state until a tap or drag release.
struct FlareVoiceSeekBar: View {
    let levels: [Double]
    let duration: TimeInterval
    let position: TimeInterval
    let colors: FlareColors
    let seek: ((TimeInterval) -> Void)?
    @GestureState private var drag: Double?
    @FocusState private var focused: Bool
    @Environment(\.layoutDirection) private var direction
    @Environment(\.flareStrings) private var strings
    @ScaledMetric(relativeTo: .caption) private var size = FlareSizes.fontSizeSm

    private var shown: TimeInterval { min(duration, max(0, drag ?? position)) }

    static func spoken(position: TimeInterval, duration: TimeInterval, strings: FlareStrings) -> String {
        func clock(_ ms: Int) -> String { "\(flareVoiceDuration(ms / 1000)).\(ms / 100 % 10)" }
        let total = Int((duration * 1000).rounded())
        let current = max(0, min(total, Int((position * 1000).rounded())))
        return strings.voicePreviewTime.replacingOccurrences(of: "{elapsed}", with: clock(current))
            .replacingOccurrences(of: "{remaining}", with: clock(total - current))
    }

    static func stepped(_ position: TimeInterval, by delta: Int, duration: TimeInterval) -> TimeInterval {
        min(duration, max(0, position + Double(delta) / 10))
    }

    private func adjust(_ delta: Int) {
        seek?(Self.stepped(shown, by: delta, duration: duration))
    }

    var body: some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            bar.focusable(seek != nil).focused($focused)
                .onKeyPress(.leftArrow) { adjust(-1); return .handled }
                .onKeyPress(.rightArrow) { adjust(1); return .handled }
        } else {
            Button { focused = true } label: { bar }
                .buttonStyle(.plain)
                .focused($focused)
                .disabled(seek == nil)
                .background {
                    if focused {
                        HStack {
                            Button("") { adjust(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
                            Button("") { adjust(1) }.keyboardShortcut(.rightArrow, modifiers: [])
                        }
                        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
                    }
                }
        }
    }

    private var bar: some View {
        VStack(spacing: FlareSizes.spacing3xs) {
            Self.waveform(levels, live: false, progress: duration > 0 ? shown / duration : 0, colors: colors)
                .frame(height: FlareSizes.controlHeightSm)
            HStack(spacing: FlareSizes.spacingXs) {
                Text(flareVoiceDuration(Int(shown)))
                HStack(spacing: 0) {
                    Text("−")
                    Text(flareVoiceDuration(Int(ceil(duration - shown))))
                }
            }
            .font(.system(size: size).monospacedDigit())
            .foregroundColor(colors.textSecondary)
            .fixedSize()
        }
        .frame(minHeight: FlareSizes.touchTargetMin)
        .overlay {
            GeometryReader { geo in
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .updating($drag) { point, value, _ in value = target(point.location.x, geo.size.width) }
                        .onEnded { point in
                            focused = true
                            seek?(target(point.location.x, geo.size.width))
                        })
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(strings.voicePreviewPosition)
        .accessibilityValue(Self.spoken(position: shown, duration: duration, strings: strings))
        .accessibilityAdjustableAction { adjust($0 == .increment ? 1 : -1) }
        .disabled(seek == nil)
    }

    private func target(_ x: CGFloat, _ width: CGFloat) -> TimeInterval {
        duration * VoicePlayerView.fraction(at: x, width: width, rtl: direction == .rightToLeft)
    }

    static func waveform(_ levels: [Double], live: Bool, progress: Double, colors: FlareColors, ink: Color? = nil)
        -> some View
    {
        let samples = FlareVoicePeaks.bars(levels, live: live)
        let wave = FlareVoiceWaveform(colors: colors, outbound: false,
                                      played: Int((progress * Double(samples.count)).rounded(.up)))
        return Canvas { context, size in
            let pitch = size.width / CGFloat(max(1, samples.count))
            for (index, level) in samples.enumerated() {
                let x = (CGFloat(index) + 0.5) * pitch
                let height = min(size.height, max(1, size.height * sqrt(level)))
                var line = Path()
                line.move(to: CGPoint(x: x, y: (size.height - height) / 2))
                line.addLine(to: CGPoint(x: x, y: (size.height + height) / 2))
                context.stroke(line, with: .color(ink ?? wave.color(at: index)), lineWidth: min(2.5, pitch * 0.6))
            }
        }
        .accessibilityHidden(true)
    }
}
