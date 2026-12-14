import SwiftUI

public enum FlareMessageMetaDensity: Sendable { case compact, normal }

/// Stable metadata row for time, mutation, ephemeral state, and the outgoing receipt. Spec: Message/MessageMeta
/// (`MessageMetaView`); placement and palette follow `spec/message-meta-placement-vectors.json`, the receipt
/// `spec/message-receipt-vectors.json`.
///
/// - `placement`: inline and bubbleFooter sit inside a bubble (the bubble lays them out); below sits under a bare
///   picture or a card in the default palette; none draws nothing.
/// - `tone`: ``FlareMessageMetaTone/onOutgoing`` inside an outgoing bubble that has not failed, else default
///   (``FlareColors/messageMetaForeground`` and the default receipt palette).
/// - A valid group summary replaces the check with a ring that can open the member list.
///   The enclosing message row owns the exterior failure badge and retry control.
public struct MessageMetaView: View {
    @ScaledMetric(relativeTo: .caption) private var metaTextSize: CGFloat = FlareSizes.fontSizeSm
    private let timestamp: String
    private let edited: Bool
    private let pinned: Bool
    private let status: FlareMessageDeliveryStatus?
    private let lifecycle: FlareMessageLifecycle?
    private let ephemeral: FlareMessageEphemeralState
    private let density: FlareMessageMetaDensity
    let placement: FlareMessageMetaPlacement
    var reservesActionSpace = false
    private let tone: FlareMessageMetaTone
    private let readSummary: FlareMessageReadSummary?
    private let conversationKind: FlareConversationKind?
    var messageID: String?
    @FocusState private var ringFocused: Bool
    @AccessibilityFocusState private var ringAccessibilityFocused: Bool
    @Environment(\.flareReadReceiptTarget) private var receiptTarget
    @Environment(\.locale) private var locale
    private let onResend: (() -> Void)?
    private let onReadReceiptOpen: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    /// - Parameter conversationKind: The read summary shows only in a group; nil takes a summary as given (the SDK
    ///   gives one only for groups).
    public init(
        timestamp: String = "",
        edited: Bool = false,
        pinned: Bool = false,
        status: FlareMessageDeliveryStatus? = nil,
        lifecycle: FlareMessageLifecycle? = nil,
        ephemeral: FlareMessageEphemeralState = .none,
        density: FlareMessageMetaDensity = .compact,
        placement: FlareMessageMetaPlacement = .bubbleFooter,
        tone: FlareMessageMetaTone = .default,
        readSummary: FlareMessageReadSummary? = nil,
        conversationKind: FlareConversationKind? = nil,
        onResend: (() -> Void)? = nil,
        onReadReceiptOpen: (() -> Void)? = nil
    ) {
        self.timestamp = timestamp
        self.edited = edited
        self.pinned = pinned
        self.status = status
        self.lifecycle = lifecycle
        self.ephemeral = ephemeral
        self.density = density
        self.placement = placement
        self.tone = tone
        self.readSummary = readSummary
        self.conversationKind = conversationKind
        self.onResend = onResend
        self.onReadReceiptOpen = onReadReceiptOpen
    }

    private var ephemeralLabel: String { Self.ephemeralLabel(lifecycle?.ephemeral ?? ephemeral, strings: strings) }

    static func ephemeralLabel(_ state: FlareMessageEphemeralState, strings: FlareStrings) -> String {
        switch state {
        case .none: return ""
        case .readOnce: return strings.messageReadOnce
        case .burnAfterRead: return strings.messageBurnAfterRead
        case .expired: return strings.messageExpired
        }
    }

    /// The time and the edited / ephemeral labels, joined.
    static func labels(timestamp: String, edited: Bool, ephemeral: String, strings: FlareStrings) -> String {
        [timestamp.isEmpty ? nil : timestamp, edited ? strings.messageEdited : nil, ephemeral.isEmpty ? nil : ephemeral]
            .compactMap { $0 }.joined(separator: " · ")
    }

    /// The status the row shows: the lifecycle's projection, else `status`; nil for incoming messages.
    private var shownStatus: FlareMessageDeliveryStatus? {
        guard status != nil || lifecycle != nil else { return nil }
        return lifecycle?.visualStatus ?? status ?? .sent
    }

    /// An isolated status is a direct-chat receipt unless the host supplies a group summary.
    var receipt: FlareMessageReceiptPresentation {
        guard let shown = shownStatus else { return .init(status: nil, ring: nil) }
        let kind = conversationKind ?? (readSummary == nil ? .single : .group)
        return flareMessageReceiptPresentation(conversationKind: kind, isSelf: true,
                                               status: shown, readSummary: readSummary)
    }

    /// Keep the counts out of the width calculation. A progress update, including
    /// the final check, must not move text or change the bubble height.
    static func reservation(labels: String, receipt: FlareMessageReceiptPresentation, pinned: Bool = false) -> String {
        var text = "\u{00A0}\u{00A0}\u{00A0}" + labels
        if pinned { text += "\u{2003}\u{2003}" }
        if let mark = receipt.mark, mark != .failed {
            text += mark == .ring ? "\u{00A0}\u{2003}\u{2003}" : "\u{00A0}\u{2003}\u{2002}"
        }
        // Allow a break before the entire reservation. Splitting it at a space or a CJK
        // character would leave the overlay on top of the last words of the message.
        return "\u{200B}" + text.map(String.init).joined(separator: "\u{2060}")
    }

    public var body: some View {
        if placement != .none { row }
    }

    private var row: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let labels = Self.labels(timestamp: timestamp, edited: edited || lifecycle?.mutation == .edited,
                                 ephemeral: ephemeralLabel, strings: strings)
        let onBubble = tone == .onOutgoing
        let textColor = onBubble ? colors.messageStatusOnOutgoing : colors.messageMetaForeground
        let receipt = self.receipt
        return HStack(
            alignment: reservesActionSpace ? .top : .center,
            spacing: density == .compact ? 5 : FlareSizes.spacing2xs
        ) {
            // A standalone metadata row may carry its own badge. A message bubble
            // already draws it at the outside edge and passes no failure here.
            if receipt.mark == .failed {
                MessageStatusView(status: .failed, onResend: onResend)
                    .frame(width: FlareSizes.touchTarget)
            }
            if pinned {
                FlareIconImage(name: "pin", size: FlareSizes.fontSizeMd)
                    .frame(width: FlareSizes.iconSizeSm, height: FlareSizes.iconSizeSm)
                    .foregroundColor(onBubble ? textColor : colors.pinned)
                    .accessibilityLabel(strings.messagePinned)
            }
            if !labels.isEmpty {
                Text(labels)
                    .font(.system(size: metaTextSize))
                    .foregroundStyle(textColor)
                    .lineLimit(1)
                    .frame(minHeight: visualLineHeight)
            }
            if let ring = receipt.ring {
                readRing(ring, color: onBubble ? colors.messageOutgoingForeground : colors.messageStatusRead)
            } else if let status = receipt.status, status != .failed {
                MessageStatusView(status: status,
                                  tint: onBubble ? colors.messageStatusOnOutgoing : nil)
                    .frame(minHeight: visualLineHeight)
            }
        }
        .frame(minHeight: lineHeight)
    }

    private var visualLineHeight: CGFloat? {
        reservesActionSpace ? max(ReactionSummaryView.visualHeight, lineHeight) : nil
    }

    private var lineHeight: CGFloat {
        max(FlareSizes.componentReadReceiptRingSize, (metaTextSize * FlareTextRoles.caption.lineHeight).rounded(.up))
    }

    @ViewBuilder
    private func readRing(_ ring: FlareMessageReadRing, color: Color) -> some View {
        let name = ring.label(strings)
        let mark = MessageReadRingView(ring: ring, color: color).frame(minHeight: visualLineHeight)
        if let onReadReceiptOpen {
            let button = Button(action: onReadReceiptOpen) {
                mark
                    .accessibilityHidden(true)
                    .frame(minWidth: FlareSizes.touchTargetMin, minHeight: FlareSizes.touchTargetMin,
                           alignment: reservesActionSpace ? .topTrailing : .center)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .flareCompactLayout(width: reservesActionSpace ? nil : FlareSizes.componentReadReceiptRingSize,
                                height: reservesActionSpace ? nil : lineHeight)
            .accessibilityLabel(ring.buttonLabel(strings, locale: locale))
            .focused($ringFocused)
            .accessibilityFocused($ringAccessibilityFocused)
            .onChange(of: receiptTarget) { target in
                guard let target, target == messageID else { return }
                ringFocused = true
                ringAccessibilityFocused = true
            }
            .modifier(MessageReceiptTip(label: name, focused: ringFocused))
            if #available(iOS 17.0, macOS 14.0, *) {
                button.onKeyPress(keys: [.return, .space], phases: .down) { _ in
                    onReadReceiptOpen()
                    return .handled
                }
            } else {
                button
            }
        } else {
            let image = mark
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(name)
                .modifier(MessageReceiptTip(label: name, focused: ringFocused))
            if #available(iOS 17.0, macOS 14.0, *) {
                image.focusable().focused($ringFocused)
            } else {
                image
            }
        }
    }
}
