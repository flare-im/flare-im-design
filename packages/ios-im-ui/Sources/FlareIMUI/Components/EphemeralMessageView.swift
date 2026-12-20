import SwiftUI

private struct EphemeralOpenKey: EnvironmentKey {
    static let defaultValue: ((FlareMessageData) -> Void)? = nil
}

private extension EnvironmentValues {
    var openEphemeral: ((FlareMessageData) -> Void)? {
        get { self[EphemeralOpenKey.self] }
        set { self[EphemeralOpenKey.self] = newValue }
    }
}

public extension View {
    /// Give the timeline an online-only explicit open action. Read receipts never invoke this.
    func flareEphemeralMessages(onOpen: ((FlareMessageData) -> Void)?) -> some View {
        environment(\.openEphemeral, onOpen)
    }
}

struct EphemeralMessageRow: View {
    let message: FlareMessageData
    let isSelf: Bool
    let selecting: Bool
    @Environment(\.openEphemeral) private var open
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let photo = message.lifecycle?.ephemeral == .readOnce
        FlareMessageCardShell(padded: true) {
            VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                if !isSelf { Text(verbatim: message.senderName).foregroundColor(colors.textSecondary) }
                HStack(spacing: FlareSizes.spacingSm) {
                    FlareIconImage(name: photo ? "eye-off" : "clock", size: FlareSizes.iconSizeLg)
                        .foregroundColor(colors.primaryText)
                    Text(photo ? strings.messageReadOnce : strings.messageBurnAfterRead).fontWeight(.semibold)
                }
                Text(isSelf
                     ? (photo ? strings.messageReadOnceSentHint : strings.messageBurnSentHint)
                     : (photo ? strings.messageReadOnceHint : strings.messageBurnHint))
                    .foregroundColor(colors.textSecondary)
                if !isSelf {
                    ButtonView(label: open == nil ? strings.messageOpenOnline : strings.messageOpenOnce,
                               disabled: selecting || open == nil, block: true) { open?(message) }
                }
                MessageMetaView(timestamp: message.timeLabel, status: isSelf ? message.status : nil, placement: .below)
            }
        }
        .frame(maxWidth: .infinity, alignment: isSelf ? .trailing : .leading)
        .padding(.horizontal, FlareSizes.componentMessageGutterInline)
        .padding(.vertical, FlareSizes.spacingSm)
    }
}

/// The only surface for a one-time grant. Closing clears the model before the overlay fades.
public struct EphemeralMessageView: View {
    @ObservedObject private var viewer: EphemeralMessageViewModel
    @Environment(\.flareStrings) private var strings

    public init(viewer: EphemeralMessageViewModel) { self.viewer = viewer }

    public var body: some View {
        VStack(spacing: FlareSizes.spacingLg) {
            HStack {
                if let seconds = viewer.seconds {
                    Text(strings.messageBurnCountdown.replacingOccurrences(of: "{seconds}", with: String(seconds)))
                }
                Spacer()
                IconButtonView(icon: "close", accessibilityLabel: strings.close, action: viewer.close)
            }
            Spacer(minLength: 0)
            switch viewer.state {
            case .loading: ProgressView().accessibilityLabel(strings.loading)
            case .failed: EmptyStateView(title: strings.messageOpenFailed, icon: "warning")
            case .expired: EmptyStateView(title: strings.messageExpired, icon: "clock")
            case .content(.text(let text)):
                ScrollView { Text(verbatim: text).textSelection(.disabled).privacySensitive() }
            case .content(.photo(let data)):
                PrivateMemoryImageView(data: data, alt: strings.messageReadOnce).privacySensitive()
            case .closed: EmptyView()
            }
            Spacer(minLength: 0)
        }
        .padding(FlareSizes.spacingLg)
    }
}

/// A private draft that never binds to the conversation's ordinary composer.
public struct EphemeralComposerView: View {
    @Environment(\.flareStrings) private var strings
    @Binding private var text: String
    private let error: String?
    private let sending: Bool
    private let onSend: () -> Void
    private let onCancel: () -> Void

    public init(text: Binding<String>, error: String?, sending: Bool,
                onSend: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self._text = text
        self.error = error
        self.sending = sending
        self.onSend = onSend
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
            Text(strings.messageBurnHint)
            InputView(text: $text, placeholder: strings.composerPlaceholder, multiline: true,
                      maxLength: 8192, disabled: sending, focusRequest: 1)
                .multilineLines(2...6)
                .autocorrectionDisabled()
                .privacySensitive()
                .accessibilityLabel(strings.messageBurnText)
            if let error { StatusBannerView(text: error, tone: .danger) }
            HStack {
                Spacer()
                ButtonView(label: strings.cancel, variant: .secondary, action: onCancel)
                ButtonView(label: strings.send, disabled: sending || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                           action: onSend)
            }
        }.padding(FlareSizes.spacingLg)
    }
}
