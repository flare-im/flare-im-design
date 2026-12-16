import SwiftUI

struct VoiceMicAnchor: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

struct VoiceFeedback: View {
    @ObservedObject var voice: ComposerVoice
    let mic: CGRect
    let width: CGFloat
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareAppStrings) private var app
    @ScaledMetric(relativeTo: .footnote) private var helper = FlareSizes.fontSizeMd

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let available = max(0, width - 2 * FlareSizes.spacingSm)
        let span = min(available, voice.tip != nil ? 260 : voice.pointer ? 226 : 320)
        let x = max(span / 2 + FlareSizes.spacingSm, min(mic.midX, width - span / 2 - FlareSizes.spacingSm))
        Group {
            if let tip = voice.tip {
                Text(tip.text(app))
                    .font(.system(size: helper, weight: .medium))
                    .foregroundColor(colors.bgPrimary)
                    .padding(.vertical, FlareSizes.spacingSm)
                    .padding(.horizontal, FlareSizes.spacingMd)
                    .background(VoiceBalloon(fill: colors.textPrimary, radius: 11, arrow: mic.midX - x))
                    .frame(width: span)
                    .offset(y: -FlareSizes.spacingMd)
            } else if voice.mode == .holding {
                VoiceHoldBubble(
                    capture: voice.capture, pointer: voice.pointer, cancelling: voice.cancelling,
                    arrow: mic.midX - x
                )
                .frame(width: span)
                .offset(y: mic.minY - (voice.pointer ? 12 : 92))
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: span, height: 0, alignment: .bottom)
        .position(x: x, y: 0)
        .allowsHitTesting(false)
    }
}

private struct VoiceBalloon: View {
    let fill: Color
    let radius: CGFloat
    let arrow: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(fill)
            .overlay(alignment: .bottom) {
                GeometryReader { bounds in
                    let inset = max(0, bounds.size.width / 2 - radius)
                    RoundedRectangle(cornerRadius: 2).fill(fill)
                        .frame(width: 12, height: 12)
                        .rotationEffect(.degrees(45))
                        .position(
                            x: bounds.size.width / 2 + max(-inset, min(inset, arrow)),
                            y: bounds.size.height - 1)
                }
            }
    }
}

struct VoiceHoldBubble: View {
    @ObservedObject var capture: InlineVoiceCapture
    let pointer: Bool
    let cancelling: Bool
    var arrow: CGFloat = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareAppStrings) private var app
    @Environment(\.flareStrings) private var strings
    @Environment(\.accessibilityReduceMotion) private var reduced
    @ScaledMetric(relativeTo: .body) private var phoneSize: CGFloat = 17
    @ScaledMetric(relativeTo: .subheadline) private var pointerSize = FlareSizes.fontSizeXl
    @ScaledMetric(relativeTo: .footnote) private var helper = FlareSizes.fontSizeMd

    private var colors: FlareColors { FlareColors.of(scheme, brand: brand) }
    private var signal: Color { cancelling ? colors.error : colors.primary }
    private var statusSize: CGFloat { pointer ? pointerSize : phoneSize }
    private var result: String {
        if cancelling { return strings.releaseToCancel }
        return capture.sendBlocked ? app.voiceReleaseKeep : app.voiceReleaseSend
    }

    private var instruction: String {
        let move = cancelling ? (pointer ? app.voiceMoveResume : app.voiceSlideResume)
            : (pointer ? app.voiceMoveCancel : app.voiceSlideCancel)
        guard !cancelling, !capture.sendBlocked, let remaining = capture.countdown else { return move }
        return move + " · " + app.voiceAutoSend(seconds: remaining)
    }

    var body: some View {
        if capture.state == .recording {
            VStack(spacing: pointer ? FlareSizes.spacingSm : FlareSizes.spacingLg) {
                meter
                    .padding(pointer ? 0 : FlareSizes.spacingMd)
                    .frame(maxWidth: pointer ? .infinity : 246, minHeight: pointer ? 29 : 68)
                    .background {
                        if !pointer { VoiceBalloon(fill: signal, radius: 24, arrow: 0) }
                    }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: FlareSizes.spacingMd) { instructions }.fixedSize()
                    VStack(spacing: FlareSizes.spacingXs) { instructions }
                }
                .padding(pointer ? 0 : FlareSizes.spacingSm)
                .background {
                    if !pointer {
                        RoundedRectangle(cornerRadius: FlareSizes.radiusCard).fill(colors.bgPrimary)
                    }
                }
            }
            .padding(pointer ? FlareSizes.spacingMd : 0)
            .background {
                if pointer { VoiceBalloon(fill: signal, radius: 19, arrow: arrow) }
            }
            .shadow(color: colors.textPrimary.opacity(0.12), radius: 8, y: 3)
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
        }
    }

    private var meter: some View {
        HStack(spacing: FlareSizes.spacingMd) {
            if cancelling { FlareIconImage(name: "close", size: statusSize, weight: .bold) }
            FlareVoiceSeekBar.waveform(
                reduced ? [] : capture.levels, live: true, progress: 1,
                colors: colors, ink: .white
            )
            .frame(height: pointer ? 29 : 36)
            Text(flareVoiceDuration(Int(capture.elapsed)))
                .font(.system(size: statusSize, weight: .semibold).monospacedDigit())
                .fixedSize()
        }
        .foregroundColor(.white)
    }

    @ViewBuilder private var instructions: some View {
        Text(result)
            .font(.system(size: statusSize, weight: .semibold))
            .foregroundColor(pointer ? .white : cancelling ? colors.errorText : colors.textPrimary)
        HStack(spacing: FlareSizes.spacingXs) {
            FlareIconImage(name: "arrow-down", size: helper)
                .rotationEffect(.degrees(cancelling ? 0 : 180))
                .accessibilityHidden(true)
            Text(instruction).font(.system(size: helper, weight: .medium))
        }
        .foregroundColor(pointer ? .white : colors.textSecondary)
    }
}
