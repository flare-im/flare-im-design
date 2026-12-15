import AVFoundation
import SwiftUI

struct FlareVideoTimeline: Equatable {
    enum Action { case play, pause, replay }

    var playing = false
    var ended = false
    private(set) var position: TimeInterval = .zero
    private(set) var duration: TimeInterval = .zero
    private(set) var buffered: Double = .zero

    var action: Action { ended ? .replay : playing ? .pause : .play }
    var fraction: Double { duration > .zero ? position / duration : .zero }

    mutating func update(position: TimeInterval, duration: TimeInterval, bufferedUntil: TimeInterval) {
        self.duration = duration.isFinite && duration > .zero ? duration : .zero
        self.position = position.isFinite ? max(.zero, position) : .zero
        if self.duration > .zero {
            self.position = ended ? self.duration : min(self.position, self.duration)
        }
        buffered = self.duration > .zero && bufferedUntil.isFinite
            ? min(1, max(.zero, bufferedUntil / self.duration)) : .zero
    }

    mutating func seek(_ fraction: Double) -> TimeInterval? {
        guard fraction.isFinite, duration > .zero else { return nil }
        position = min(1, max(.zero, fraction)) * duration
        ended = position == duration
        return position
    }

    func clock(at fraction: Double?) -> String {
        let elapsed = fraction.map { $0 * duration } ?? position
        func display(_ value: TimeInterval) -> String {
            flareVoiceDuration(Int(min(Double(Int32.max), max(.zero, value))))
        }
        return "\(display(elapsed)) / \(display(duration))"
    }
}

struct FlareVideoControls: View {
    let player: AVPlayer
    let timeline: FlareVideoTimeline
    let toggle: () -> Void
    let seek: (Double) -> Void

    @Environment(\.flareStrings) private var strings
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.layoutDirection) private var direction
    @Environment(\.flareControlMetrics) private var controls
    @GestureState private var scrubbing: Double?

    private var colors: FlareColors { FlareColors.of(.dark, brand: brand) }
    private var playing: Bool { timeline.action == .pause }

    var body: some View {
        VStack(spacing: .zero) {
            ZStack {
                Color.clear
                FlareVideoFrames(player: player).allowsHitTesting(false)
                if !playing {
                    IconView("play", size: FlareSizes.iconSizeXl + FlareSizes.spacingMd, color: colors.mediaOnStage)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(perform: toggle)
            .accessibilityHidden(true)
            HStack(spacing: .zero) {
                Button(action: toggle) {
                    Image(systemName: flareIconSymbol(playing ? "pause" : "play"))
                        .font(.system(size: controls.glyph))
                        .foregroundColor(colors.mediaOnStage)
                        .frame(width: FlareSizes.touchTarget, height: FlareSizes.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(playing ? strings.pause : strings.play)
                .keyboardShortcut(.space, modifiers: [])
                track.padding(.leading, FlareSizes.spacingSm)
                    .padding(.trailing, FlareSizes.spacingMd)
                Text(timeline.clock(at: scrubbing))
                    .font(.system(size: FlareSizes.fontSizeSm)).monospacedDigit()
                    .foregroundColor(colors.mediaOnStage)
                    .fixedSize()
            }
            .padding([.leading, .bottom], FlareSizes.spacingSm)
            .padding(.trailing, FlareSizes.spacingLg)
        }
    }

    private var track: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let rtl = direction == .rightToLeft
            ZStack(alignment: .leading) {
                Capsule().fill(colors.mediaOnStage.opacity(FlareOpacity.tintWeak))
                Capsule().fill(colors.mediaOnStage.opacity(FlareOpacity.dim))
                    .frame(width: width * timeline.buffered)
                Capsule().fill(colors.mediaOnStage)
                    .frame(width: width * (scrubbing ?? timeline.fraction))
            }
            .frame(height: FlareSizes.spacingXs)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: .zero)
                .updating($scrubbing) { point, preview, _ in
                    preview = VoicePlayerView.fraction(at: point.location.x, width: width, rtl: rtl)
                }
                .onEnded { point in
                    seek(VoicePlayerView.fraction(at: point.location.x, width: width, rtl: rtl))
                })
        }
        .frame(height: FlareSizes.touchTarget)
        .allowsHitTesting(timeline.duration > .zero)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(strings.progressBarLabel)
        .accessibilityValue(timeline.clock(at: scrubbing))
        .accessibilityAdjustableAction { direction in
            guard timeline.duration > .zero else { return }
            let step = 1 / timeline.duration
            seek(timeline.fraction + (direction == .increment ? step : -step))
        }
    }
}
