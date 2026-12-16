import SwiftUI

/// The chat composer sends at the time limit. Standalone capture (for example,
/// a file requested by a form) still requires explicit submission.
public struct InlineVoiceComposerView: View {
    private let disabled: Bool
    private let sendBlocked: Bool
    private let sendAtLimit: Bool
    private let onKeyboard: () -> Void
    private let onSend: (URL, Int) async -> Bool
    @StateObject private var capture = InlineVoiceCapture()

    public init(disabled: Bool = false, onKeyboard: @escaping () -> Void,
                onSend: @escaping (URL, Int) async -> Bool) {
        self.init(disabled: disabled, sendAtLimit: false, onKeyboard: onKeyboard, onSend: onSend)
    }

    init(disabled: Bool, sendBlocked: Bool = false, sendAtLimit: Bool, onKeyboard: @escaping () -> Void,
         onSend: @escaping (URL, Int) async -> Bool) {
        self.disabled = disabled
        self.sendBlocked = sendBlocked
        self.sendAtLimit = sendAtLimit
        self.onKeyboard = onKeyboard
        self.onSend = onSend
    }

    public var body: some View {
        InlineVoiceBar(capture: capture, disabled: disabled, sendBlocked: sendBlocked, sendAtLimit: sendAtLimit,
                       onKeyboard: onKeyboard, onSend: onSend)
        .onDisappear { capture.cancel() }
    }
}

struct InlineVoiceBar: View {
    @ObservedObject var capture: InlineVoiceCapture
    let disabled: Bool
    var sendBlocked = false
    let sendAtLimit: Bool
    let onKeyboard: () -> Void
    let onSend: (URL, Int) async -> Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.scenePhase) private var phase
    @Environment(\.flareAppStrings) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.flareStrings) private var strings
    @ScaledMetric(relativeTo: .subheadline) private var textSize = FlareSizes.fontSizeLg
    @ScaledMetric(relativeTo: .footnote) private var hintSize = FlareSizes.fontSizeMd

    private var colors: FlareColors { FlareColors.of(scheme, brand: brand) }

    var body: some View {
        VStack(spacing: FlareSizes.spacingXs) {
            Group {
                switch capture.state {
                case .idle: ready
                case .recording, .paused: recording
                case .confirmingDiscard: confirmation
                }
            }
            .padding(.horizontal, FlareSizes.spacingXs)
            .padding(.vertical, FlareSizes.spacing2xs)
            .background(colors.bgPrimary)
            .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusCard))
            .overlay(RoundedRectangle(cornerRadius: FlareSizes.radiusCard).strokeBorder(colors.borderPrimary, lineWidth: 1))
            if let remaining = capture.countdown, !sendBlocked {
                Text(app.voiceAutoSend(seconds: remaining)).font(.system(size: hintSize)).foregroundColor(colors.errorText)
            }
            if let failure = capture.failure, capture.state != .confirmingDiscard {
                Text(failure == .short ? app.voiceContinueShort : failure.message(strings)).font(
                    .system(size: hintSize)
                ).foregroundColor(colors.errorText)
            }
            if sendBlocked, capture.state != .confirmingDiscard, capture.failure == nil || capture.state != .idle {
                Text(strings.inlineVoiceComposerOffline)
                    .font(.system(size: hintSize)).foregroundColor(colors.warningText)
                    .multilineTextAlignment(.center)
            }
        }
        .onAppear { capture.sendBlocked = sendBlocked }
        .onChange(of: sendBlocked) { capture.sendBlocked = $0 }
        .onChange(of: disabled) { value in if value { capture.suspend() } }
        .onChange(of: phase) { value in
            if value != .active { capture.suspend() }
        }
    }

    private var ready: some View {
        HStack(spacing: FlareSizes.spacingXs) {
            key("keyboard", strings.back) { capture.cancel(); onKeyboard() }
            Text(strings.voiceMaxDuration.replacingOccurrences(of: "{seconds}", with: String(Int(InlineVoiceCapture.limit))))
                .font(.system(size: textSize)).foregroundColor(colors.textSecondary)
                .frame(maxWidth: .infinity)
            key("mic", strings.inlineVoiceComposerStart, accent: true, blocked: disabled || capture.busy) {
                capture.schedule { await start() }
            }
        }
    }

    private var recording: some View {
        ViewThatFits(in: .horizontal) {
            controls(stacked: false)
            VStack(spacing: FlareSizes.spacingXs) {
                if capture.state == .paused { preview }
                controls(stacked: true)
            }
        }
    }

    private var preview: some View {
        FlareVoiceSeekBar(levels: capture.levels, duration: capture.elapsed, position: capture.previewPosition,
                          colors: colors, seek: capture.busy || capture.elapsed == 0 ? nil : { value in
                    capture.schedule { await capture.seek(to: value) }
        })
        .frame(minWidth: hintSize * 9)
    }

    private func controls(stacked: Bool) -> some View {
        HStack(spacing: FlareSizes.spacingXs) {
            key("delete", strings.inlineVoiceComposerDiscard, blocked: capture.busy, action: capture.requestDiscard)
            if capture.state == .paused {
                key(capture.playing ? "pause" : "play", strings.inlineVoiceComposerPreview, blocked: capture.busy) {
                    capture.schedule { await capture.preview() }
                }
                if !stacked { preview }
                else { Spacer(minLength: 0) }
                if capture.elapsed < InlineVoiceCapture.limit {
                    key("mic", strings.inlineVoiceComposerResume, accent: true,
                        blocked: disabled || !capture.canResume
                    ) { capture.schedule { await start() } }
                }
                key("send", strings.sendVoice, accent: true,
                    blocked: disabled || sendBlocked || !capture.canSend, action: send)
                    .accessibilityHint(sendBlocked ? strings.inlineVoiceComposerOffline : "")
            } else {
                FlareVoiceSeekBar.waveform(reduceMotion ? [] : capture.levels, live: true, progress: 1, colors: colors)
                    .frame(height: textSize)
                Text(flareVoiceDuration(Int(capture.elapsed)))
                    .font(.system(size: textSize).monospacedDigit()).foregroundColor(colors.textSecondary)
                    .fixedSize()
                key("pause", strings.inlineVoiceComposerPause, accent: true, action: capture.pause)
            }
        }
    }

    private var confirmation: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: FlareSizes.spacingSm) { confirmationItems }.fixedSize(horizontal: true, vertical: false)
            VStack(spacing: FlareSizes.spacingSm) { confirmationItems }
        }
    }

    @ViewBuilder private var confirmationItems: some View {
        Text(strings.voiceDiscardConfirm).font(.system(size: textSize)).foregroundColor(colors.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
        ButtonView(label: strings.cancel, variant: .quiet, size: .sm, maintainTouchTarget: true) {
            capture.answerDiscard(false)
        }
        ButtonView(label: strings.inlineVoiceComposerDiscard, variant: .danger, size: .sm, maintainTouchTarget: true) {
            capture.answerDiscard(true)
        }
    }

    private func key(_ icon: String, _ label: String, accent: Bool = false, blocked: Bool = false,
                     action: @escaping () -> Void) -> some View {
        IconButtonView(icon: icon, accessibilityLabel: label, disabled: blocked,
                       tint: accent ? colors.primaryText : colors.textSecondary,
                       customSize: FlareSizes.touchTargetMin, action: action)
            .asComposerKey()
            .help(label)
    }

    func start() async {
        if sendAtLimit {
            await capture.start(onLimit: { send() })
        } else {
            await capture.start(onLimit: nil)
        }
    }

    private func send() {
        capture.submit(onSend, onAccepted: onKeyboard)
    }
}
