import SwiftUI

/// Attach this to the chat pane (timeline and composer) to cover the entire pane.
/// A standalone MessageListView hosts the same overlay over its own bounds.
public extension View {
    func flareMessageMenuHost() -> some View {
        environment(\.hasMessageMenuHost, true)
            .overlayPreferenceValue(MessagePopupKey.self) { popup in
                if let popup {
                    GeometryReader { proxy in
                        MessageMenuLayer(popup: popup, point: proxy[popup.anchor], size: proxy.size)
                            .id(popup.message.id)
                    }
                }
            }
    }
}

private enum HasMessageMenuHost: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var hasMessageMenuHost: Bool {
        get { self[HasMessageMenuHost.self] }
        set { self[HasMessageMenuHost.self] = newValue }
    }
}

struct MessageMenuHost: ViewModifier {
    @Environment(\.hasMessageMenuHost) private var hosted
    func body(content: Content) -> some View {
        if hosted { content } else { content.flareMessageMenuHost() }
    }
}

struct MessagePopup {
    enum Surface: Equatable {
        case sheet, menu, strip
    }
    let anchor: Anchor<CGPoint>
    let surface: Surface
    let message: FlareMessageData
    let media: MessageMediaMenu
    let source: FlareMessageMenuSource
    let prefetcher: FlareMessageMenuPrefetcher
    let onReact: ((FlareMessageData, String) -> Void)?
    let dismiss: () -> Void
    let finish: () -> Void
}

enum MessagePopupKey: PreferenceKey {
    static let defaultValue: MessagePopup? = nil
    static func reduce(value: inout MessagePopup?, nextValue: () -> MessagePopup?) {
        if let next = nextValue() { value = next }
    }
}

private struct MessageMenuLayer: View {
    let popup: MessagePopup
    let point: CGPoint
    let size: CGSize

    @Environment(\.flareCompactOverlays) private var compact
    @Environment(\.flareStrings) private var copy
    @Environment(\.flareFeedback) private var feedback
    private var strings: FlareStrings {
        popup.media.labels(for: popup.message, wide: !compact, strings: copy)
    }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @State private var presence = UUID()
    @State private var choosingReaction = false

    var body: some View {
        let actions = MessagePointerActions(source: popup.source, message: popup.message, strings: strings,
                                            handlesReactions: popup.onReact != nil)
        Group {
            if let feedback {
                surface(actions)
                    .modifier(FlareToastLayer(feedback: feedback, presenter: .layer(presence)))
                    .onAppear { feedback.layerPresented(presence, kind: .modal) }
                    .onDisappear { feedback.layerDismissed(presence) }
            } else {
                surface(actions)
            }
        }
        .onAppear { refresh(actions) }
        .onChange(of: actions) { refresh($0) }
    }

    private func refresh(_ actions: MessagePointerActions) {
        if actions.loading {
            popup.prefetcher.ask(popup.message.id, popup.source.prefetch)
        } else if popup.surface == .strip && !actions.canReact {
            popup.dismiss()
        }
    }

    @ViewBuilder private func surface(_ actions: MessagePointerActions) -> some View {
        if popup.surface == .sheet {
            MessageSheetOverlay(appearance: .message, onDismiss: popup.dismiss) {
                if actions.loading {
                    Text(strings.messageMenuLoading).padding(FlareSizes.spacingLg)
                } else {
                    MessageListView.menuSheet(popup.message, menu: popup.source, strings: strings,
                                              onReact: popup.onReact, done: popup.finish)
                }
            }
            .onAppear { FlareLayerPlatform.endEditing() }
        } else {
            pointer(actions)
        }
    }

    private func pointer(_ actions: MessagePointerActions) -> some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let strip = popup.surface == .strip && actions.canReact
        let picker = choosingReaction && actions.canReact
        let layout = MessagePopupLayout(size: size, point: point, actions: actions,
                                        strip: strip, picker: picker, scale: textScale)
        return ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle()).onTapGesture(perform: popup.dismiss).accessibilityHidden(true)
            Group {
                if strip {
                    MessageReactionStrip(reactions: flareQuickReactions, selectedReactions: popup.message.selectedReactions,
                                         onReact: react, presentation: .pointer)
                        .background {
                            Button(action: popup.dismiss) { EmptyView() }
                                .keyboardShortcut(.cancelAction)
                                .accessibilityHidden(true)
                        }
                        .accessibilityAction(.escape, popup.dismiss)
                        .accessibilityAddTraits(.isModal)
                } else {
                    MessagePointerMenu(actions: actions, selectedReactions: popup.message.selectedReactions,
                                       onAction: perform, onReact: react, dismiss: popup.dismiss,
                                       width: layout.width, height: layout.height, choosingReaction: $choosingReaction)
                }
            }
            .frame(width: layout.width, height: layout.height)
            .background {
                RoundedRectangle(cornerRadius: FlareSizes.radiusCard)
                    .fill(colors.bgPrimary)
                    .shadow(color: colors.textPrimary.opacity(0.09), radius: 12, y: 6)
                    .shadow(color: colors.textPrimary.opacity(0.04), radius: 2, y: 1)
            }
            .position(layout.center)
        }
    }

    private func perform(_ id: String) {
        guard popup.source.entries(for: popup.message, strings: strings)?.contains(where: {
            $0.id == id && $0.enabled
        }) == true else { return }
        popup.finish()
        popup.source.perform(popup.message, id)
    }

    private func react(_ emoji: String) {
        guard let onReact = popup.onReact, popup.source.availability(popup.message)?.canReact == true else { return }
        popup.finish()
        onReact(popup.message, emoji)
    }
}

/// Keep the command surface entirely inside its chat pane, including at the
/// bottom of the last visible row. Short windows scroll within the menu.
struct MessagePopupLayout {
    let width: CGFloat
    let height: CGFloat
    let center: CGPoint

    init(size: CGSize, point: CGPoint, actions: MessagePointerActions, strip: Bool, picker: Bool, scale: CGFloat) {
        let reactionWidth = FlareSizes.touchTargetMin * CGFloat(flareQuickReactions.count)
        let menuWidth = FlareSizes.componentMessageContextMenuWidth * max(1, scale)
        let menuHeight = ActionMenuSurface.Layout.message.height(rows: actions.items.count, sections: actions.sections.count)
        let hit = FlareSizes.componentMessageReactionHitHeight
        width = min(size.width, strip ? reactionWidth : (picker ? FlareSizes.componentMessageReactionPickerWidth : menuWidth))
        height = min(size.height, strip ? hit : (picker ? hit * 2 : menuHeight))
        let x = min(max(0, point.x), size.width - width)
        let y = point.y + height <= size.height ? point.y : max(0, min(size.height - height, point.y - height))
        center = CGPoint(x: x + width / 2, y: y + height / 2)
    }
}
