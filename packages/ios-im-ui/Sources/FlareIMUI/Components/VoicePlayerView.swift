import SwiftUI

// MARK: - VoicePlayer

/// Voice player — playable voice message bubble with waveform, speed and transcript.
/// Spec: Message/VoicePlayer (`VoicePlayerView`).
public struct VoicePlayerView: View {
    private let durationLabel: String
    private let elapsedLabel: String?
    let progress: Double
    private let playing: Bool
    private let amplitudes: [Double]
    private let speed: Double
    private let transcript: String?
    private let transcriptOpen: Bool
    private let unplayed: Bool
    private let outbound: Bool
    private let onToggle: (() -> Void)?
    let onSeek: ((Double) -> Void)?
    private let onCycleSpeed: (() -> Void)?
    private let onToggleTranscript: (() -> Void)?
    private var remainingSeconds: Int?
    @GestureState private var scrubbing: Double?
    @Environment(\.layoutDirection) private var direction
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    @ScaledMetric(relativeTo: .caption) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(durationLabel: String, elapsedLabel: String? = nil, progress: Double = 0,
                playing: Bool = false, amplitudes: [Double] = [], speed: Double = 1,
                transcript: String? = nil, transcriptOpen: Bool = false, unplayed: Bool = false,
                outbound: Bool = false, onToggle: (() -> Void)? = nil, onSeek: ((Double) -> Void)? = nil,
                onCycleSpeed: (() -> Void)? = nil, onToggleTranscript: (() -> Void)? = nil) {
        self.durationLabel = durationLabel; self.elapsedLabel = elapsedLabel; self.progress = progress.isFinite ? min(1, max(0, progress)) : 0
        self.playing = playing; self.amplitudes = amplitudes; self.speed = speed.isFinite && speed > 0 ? speed : 1
        self.transcript = transcript; self.transcriptOpen = transcriptOpen; self.unplayed = unplayed
        self.outbound = outbound; self.onToggle = onToggle; self.onSeek = onSeek
        self.onCycleSpeed = onCycleSpeed; self.onToggleTranscript = onToggleTranscript
    }

    private static let barCount = 32

    private var bars: [Double] {
        if amplitudes.isEmpty {
            return (0..<Self.barCount).map { 0.3 + 0.4 * (sin(Double($0) * 0.5) * 0.5 + 0.5) }
        }
        var out = [Double]()
        for i in 0..<Self.barCount { out.append(amplitudes[i % amplitudes.count]) }
        return out
    }

    private var speedLabel: String {
        if let integer = Int(exactly: speed) {
            return "\(integer)×"
        }
        return String(format: "%.1f×", speed)
    }

    /// MessageBubbleView already draws the surface, tail, padding and directional foreground.
    func inMessage(seconds: Int) -> Self {
        var copy = self
        copy.remainingSeconds = seconds
        return copy
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if remainingSeconds != nil {
            ViewThatFits(in: .horizontal) {
                bar(colors)
                VStack(spacing: .zero) {
                    HStack(spacing: FlareSizes.spacingXs) {
                        playButton(colors)
                        waveform(colors)
                    }
                    HStack(spacing: FlareSizes.spacingSm) {
                        time(colors)
                        speedButton(colors)
                    }
                }
            }
        } else {
            let shape = flareBubbleShape(outbound ? .bottomTrailing : .bottomLeading)
            VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                bar(colors)
                if transcript != nil { transcriptSection(colors) }
            }
            .padding(FlareSizes.spacingMd)
            .background(shape.fill(outbound ? colors.bgSelected : colors.bgPrimary)
                .overlay(shape.stroke(outbound ? colors.primary.opacity(FlareOpacity.tintStrong) : colors.borderPrimary,
                                      lineWidth: 1)))
        }
    }

    private func bar(_ colors: FlareColors) -> some View {
        HStack(spacing: FlareSizes.spacingXs) {
            playButton(colors)
            waveform(colors)
            time(colors)
            speedButton(colors)
        }
    }

    private var timeLabel: String { playing ? (elapsedLabel ?? durationLabel) : durationLabel }

    private func time(_ colors: FlareColors) -> some View {
        Text(timeLabel)
            .font(.system(size: FlareSizes.fontSizeSm * textScale).monospacedDigit())
            .foregroundColor(bodyForeground ?? colors.textTertiary)
            .fixedSize()
    }

    private func playButton(_ colors: FlareColors) -> some View {
        let side = FlareSizes.componentIconButtonSideMd
        return Button { onToggle?() } label: {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [colors.primary, colors.primaryHover],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: flareIconSymbol(playing ? "pause" : "play"))
                        .font(.system(size: FlareSizes.componentIconButtonGlyphSm, weight: .semibold))
                        .foregroundColor(.white)
                }
                .frame(width: side, height: side)
                if unplayed && !playing {
                    Circle().fill(colors.error).frame(width: FlareSizes.spacingSm, height: FlareSizes.spacingSm)
                        .overlay(Circle().stroke(colors.bgPrimary, lineWidth: 1))
                        .offset(x: FlareSizes.spacing3xs, y: -FlareSizes.spacing3xs)
                }
            }
            .flareTouchTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playing ? strings.pause : strings.play)
        .accessibilityValue(remainingSeconds.map(strings.voiceSeconds) ?? timeLabel)
    }

    /// A waveform fits a single hairline and a gap per sample. Narrow panes compress the gaps.
    private func waveform(_ colors: FlareColors) -> some View {
        let samples = CGFloat(Self.barCount)
        let filled = Int(((scrubbing ?? progress) * Double(Self.barCount)).rounded())
        let ink = bodyForeground ?? colors.primary
        return GeometryReader { geo in
            let width = geo.size.width
            HStack(spacing: max(0, (width - samples) / (samples - 1))) {
                ForEach(Array(bars.enumerated()), id: \.offset) { i, amp in
                    Capsule().fill(i < filled ? ink : ink.opacity(FlareOpacity.dim))
                        .frame(width: 1, height: max(1, min(1, CGFloat(amp)) * FlareSizes.controlHeightSm))
                }
            }
            .frame(width: width, height: geo.size.height)
            .contentShape(Rectangle())
            .preference(key: VoiceSeekBounds.self, value: onSeek == nil ? nil : geo.frame(in: .named(VoiceSeekBounds.row)))
            .simultaneousGesture(scrub(width: width))
            .simultaneousGesture(SpatialTapGesture().onEnded { point in
                onSeek?(Self.fraction(at: point.location.x, width: width, rtl: direction == .rightToLeft))
            })
        }
        .frame(minWidth: FlareSizes.touchTargetMin, maxWidth: samples * (1 + FlareSizes.spacing3xs),
               minHeight: FlareSizes.touchTargetMin, maxHeight: FlareSizes.touchTargetMin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(strings.progressBarLabel)
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { delta in
            let step = 1 / Double(Self.barCount)
            onSeek?(min(1, max(0, progress + (delta == .increment ? step : -step))))
        }
        .accessibilityHidden(onSeek == nil)
    }

    private func scrub(width: CGFloat) -> some Gesture {
        DragGesture()
            .updating($scrubbing) { point, preview, _ in
                guard onSeek != nil, abs(point.translation.width) > abs(point.translation.height) else { return }
                preview = Self.fraction(at: point.location.x, width: width, rtl: direction == .rightToLeft)
            }
            .onEnded { point in
                guard abs(point.translation.width) > abs(point.translation.height) else { return }
                onSeek?(Self.fraction(at: point.location.x, width: width, rtl: direction == .rightToLeft))
            }
    }

    static func fraction(at x: CGFloat, width: CGFloat, rtl: Bool) -> Double {
        guard width > 0 else { return 0 }
        let ratio = min(1, max(0, x / width))
        return rtl ? 1 - ratio : ratio
    }

    private func speedButton(_ colors: FlareColors) -> some View {
        Button { onCycleSpeed?() } label: {
            Text(speedLabel)
                .font(.system(size: FlareSizes.fontSizeXs * textScale, weight: .semibold).monospacedDigit())
                .foregroundColor(colors.textSecondary)
                .padding(.horizontal, FlareSizes.spacing2xs).padding(.vertical, FlareSizes.spacingXs)
                .background(Capsule().fill(colors.bgSecondary)
                    .overlay(Capsule().stroke(colors.borderPrimary, lineWidth: 1)))
                .fixedSize()
                .flareTouchTarget()
        }.buttonStyle(.plain)
    }

    @ViewBuilder
    private func transcriptSection(_ colors: FlareColors) -> some View {
        Button { onToggleTranscript?() } label: {
            HStack(spacing: FlareSizes.spacingXs) {
                Image(systemName: "doc.text").font(.system(size: FlareSizes.iconSizeXs))
                Text(transcriptOpen ? strings.hideTranscript : strings.showTranscript)
                    .font(.system(size: FlareSizes.fontSizeSm * textScale, weight: .medium))
            }.foregroundColor(colors.primaryText)
        }.buttonStyle(.plain)

        if let transcript, transcriptOpen {
            Divider().overlay(colors.borderPrimary)
            Text(transcript).font(.system(size: FlareSizes.fontSizeMd * textScale)).foregroundColor(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The row's swipe-to-reply recognizer must yield to a drag that started on the waveform.
struct VoiceSeekBounds: PreferenceKey {
    static let row = UUID()
    static let defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let bounds = nextValue() { value = bounds }
    }
}
