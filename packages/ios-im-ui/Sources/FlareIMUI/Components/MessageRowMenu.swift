import SwiftUI

/// Measured around the content, before the row expands to fill the timeline.
enum MessageBubbleAnchor: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let anchor = nextValue() { value = anchor }
    }
}

struct MessageMenuTarget: Equatable {
    let id: String
    var surface: MessagePopup.Surface = .sheet
    var point: CGPoint = .zero
    var imageIndex: Int?
}

extension FlareMessageData {
    var selectedReactions: Set<String> {
        Set(reactions.lazy.filter(\.reactedBySelf).map(\.emoji))
    }
}

/// The entire row owns hover, including the gap between the text and buttons.
/// An overlay never participates in the message's width calculation.
struct MessageRowMenu: ViewModifier {
    let message: FlareMessageData
    let outgoing: Bool
    let source: FlareMessageMenuSource?
    let states: [String: FlareMediaDownloadState]
    let prefetcher: FlareMessageMenuPrefetcher
    let onReact: ((FlareMessageData, String) -> Void)?
    @Binding var target: MessageMenuTarget?
    @Binding var pending: String?
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.layoutDirection) private var direction
    @State private var hovered = false
    @FocusState private var focused: Bool
    @FocusState private var toolsFocused: Bool

    func body(content: Content) -> some View {
        if let source {
            row(content, source)
                .environment(\.messageAlbumMenu, { index in open(.sheet, point: .zero, imageIndex: index) })
                .anchorPreference(key: MessagePopupKey.self, value: .point(target?.point ?? .zero)) { anchor in
                    guard let target, target.id == message.id else { return nil }
                    let key = flareMediaDownloadStateKey(message, imageIndex: target.imageIndex)
                    let state = key.flatMap { states[$0] }
                    let scoped = source.targeting(message, index: target.imageIndex, state: state, strings: strings)
                    return MessagePopup(anchor: anchor, surface: target.surface, message: message,
                                        media: MessageMediaMenu(index: target.imageIndex, state: state),
                                        source: scoped, prefetcher: prefetcher, onReact: onReact,
                                        dismiss: dismiss, finish: { self.target = nil })
                }
                .onDisappear {
                    if target?.id == message.id { target = nil }
                    if pending == message.id { pending = nil }
                }
        } else {
            content
        }
    }

    @ViewBuilder private func row(_ content: Content, _ source: FlareMessageMenuSource) -> some View {
        if FlareMessageMenuSource.pointerIdiom {
            let colors = FlareColors.of(scheme, brand: brand)
            content
                .flareMessageFocus($focused) { open(.menu, point: .zero) }
                .flareFocusRing(focused, cornerRadius: FlareSizes.radiusMd, color: colors.borderSelected)
                .overlayPreferenceValue(MessageAlbumTiles.self) { anchors in
                    if target == nil {
                        GeometryReader { proxy in
                            let frames = anchors.mapValues { proxy[$0] }
                            MessageSecondaryClick { point in
                                open(.menu, point: point, imageIndex: MessageAlbumTiles.index(at: point, frames: frames))
                            }
                        }
                    }
                }
                .overlayPreferenceValue(MessageBubbleAnchor.self) { anchor in
                    if let anchor, (hovered || focused || toolsFocused) && target == nil {
                        GeometryReader { proxy in
                            toolbar(source, bubble: proxy[anchor], size: proxy.size, colors: colors)
                        }
                    }
                }
                .onHover { hovered = $0 }
        } else {
            content
        }
    }

    private func open(_ surface: MessagePopup.Surface, point: CGPoint, imageIndex: Int? = nil) {
        pending = nil
        target = MessageMenuTarget(id: message.id, surface: surface, point: point, imageIndex: imageIndex)
    }

    private func dismiss() {
        let restore = target?.surface != .sheet
        target = nil
        if restore { DispatchQueue.main.async { focused = true } }
    }

    private func toolbar(_ source: FlareMessageMenuSource, bubble: CGRect,
                         size: CGSize, colors: FlareColors) -> some View {
        let actions = MessagePointerActions(source: source, message: message, strings: strings,
                                            handlesReactions: onReact != nil)
        let layout = MessageToolsLayout(bubble: bubble, size: size, placeLeft: outgoing != (direction == .rightToLeft),
                                        canReact: actions.canReact, canReply: actions.canReply)
        return HStack(spacing: .zero) {
            if layout.expanded && actions.canReact {
                IconButtonView(icon: "reaction", accessibilityLabel: strings.messageActionReactions,
                               customSize: layout.side) {
                    open(.strip, point: layout.trigger)
                }
                .help(strings.messageActionReactions)
            }
            if layout.expanded && actions.canReply {
                IconButtonView(icon: "reply", accessibilityLabel: strings.messageActionReply,
                               customSize: layout.side) {
                    guard source.entries(for: message, strings: strings)?.contains(where: {
                        $0.id == "reply" && $0.enabled
                    }) == true else { return }
                    source.perform(message, "reply")
                }
                .help(strings.messageActionReply)
            }
            IconButtonView(icon: "more", accessibilityLabel: strings.more, customSize: layout.side) {
                open(.menu, point: layout.trigger)
            }
            .help(strings.more)
        }
        .focused($toolsFocused)
        .padding(1)
        .background(RoundedRectangle(cornerRadius: 9).fill(colors.bgPrimary))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(colors.borderPrimary, lineWidth: 1)
            .allowsHitTesting(false))
        .shadow(color: colors.textPrimary.opacity(0.04), radius: 3.5, y: 2)
        .position(layout.center)
        .accessibilityElement(children: .contain)
    }
}

struct MessageToolsLayout {
    let side: CGFloat = 34
    let expanded: Bool
    let center: CGPoint
    let trigger: CGPoint

    init(bubble: CGRect, size: CGSize, placeLeft: Bool, canReact: Bool, canReply: Bool) {
        let gap = FlareSizes.spacingSm
        let available = placeLeft ? bubble.minX : size.width - bubble.maxX
        let fullWidth = side * CGFloat(1 + (canReact ? 1 : 0) + (canReply ? 1 : 0)) + 2
        expanded = available >= fullWidth + gap
        let height = side + 2
        let width = expanded ? fullWidth : height
        let x = placeLeft ? bubble.minX - gap - width : bubble.maxX + gap
        let left = max(0, min(size.width - width, x))
        let y = max(0, min(size.height - height, bubble.minY))
        center = CGPoint(x: left + width / 2, y: y + height / 2)
        trigger = CGPoint(x: left, y: y + height)
    }
}
