import SwiftUI

public extension View {
    /// Install on the chat pane containing the timeline and composer. Only the
    /// overlay consumes the composer anchor. Opening it never resizes the timeline.
    func flareComposerPanelHost() -> some View {
        environment(\.composerPanelHosted, true)
            .modifier(VoiceDraftHost())
            .overlayPreferenceValue(ComposerPopupKey.self) { popup in
                if let popup {
                    GeometryReader { proxy in
                        ComposerPanelLayer(popup: popup, composer: proxy[popup.anchor], size: proxy.size)
                    }
                }
            }
    }
}

private enum ComposerPanelHosted: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var composerPanelHosted: Bool {
        get { self[ComposerPanelHosted.self] }
        set { self[ComposerPanelHosted.self] = newValue }
    }
}

/// Standalone composers have no timeline ancestor. Extend the overlay upward
/// to the window top without reserving space for it in the parent stack.
struct ComposerPanelHost: ViewModifier {
    @Environment(\.composerPanelHosted) private var hosted

    // The keyboard shortens the host. Reserve the header, search field and three padded member
    // rows (also enough for two emoji rows and their captions) before allowing the draft to grow.
    static func dockedSpace(in height: CGFloat) -> (picker: CGFloat, editor: CGFloat) {
        let controls = FlareSizes.componentComposerToolbarIcon + FlareSearchBarAppearance.compact.height(readOnly: false)
        let insets = FlareSizes.spacing2sm + 2 * FlareSizes.spacingSm + FlareSizes.spacing2md
        let results = 3 * (MentionPickerView.dockedAvatarSize + 2 * FlareSizes.spacingSm)
        let editorInsets = ComposerFocus.idle.thickness + FlareSizes.spacingXs + 2 * FlareSizes.spacing2sm
        let minimum = controls + insets + results
        let available = height - FlareSizes.headerHeightMobile - FlareSizes.componentComposerActionWidth - editorInsets
        let editor = max(FlareSizes.spacing2xl, available - minimum)
        return (max(0, available - editor), editor)
    }

    func body(content: Content) -> some View {
        if hosted {
            content
        } else {
            content.overlayPreferenceValue(ComposerPopupKey.self) { popup in
                if let popup {
                    GeometryReader { proxy in
                        let above = max(0, proxy.frame(in: .global).minY)
                        let size = CGSize(width: proxy.size.width, height: proxy.size.height + above)
                        ComposerPanelLayer(popup: popup, composer: proxy[popup.anchor].offsetBy(dx: 0, dy: above), size: size)
                            .frame(width: size.width, height: size.height)
                            .offset(y: -above)
                    }
                }
            }
        }
    }
}

struct ComposerPopup {
    let anchor: Anchor<CGRect>
    let panel: ComposerPanel
    let content: AnyView
    let dismiss: () -> Void
}

struct ComposerPopupKey: PreferenceKey {
    static let defaultValue: ComposerPopup? = nil
    static func reduce(value: inout ComposerPopup?, nextValue: () -> ComposerPopup?) {
        if let next = nextValue() { value = next }
    }
}

enum ComposerPanelPlacement {
    static func frame(for panel: ComposerPanel, composer: CGRect, in size: CGSize,
                      direction: LayoutDirection) -> CGRect {
        let emoji = panel == .emoji
        let left = min(size.width, max(0, composer.minX))
        let right = min(size.width, max(0, composer.maxX))
        let available = right - left
        let inset = min(available / 2, FlareSizes.spacing2sm)
        let width = min(available - 2 * inset,
                        emoji ? FlareSizes.componentEmojiPanelWidth : FlareSizes.componentComposerPanelWidth)
        let bottom = min(size.height, max(0, composer.minY - FlareSizes.spacing2xs))
        let height = min(bottom, emoji ? FlareSizes.componentEmojiPanelHeight : FlareComposerActionPanel.defaultDesktopHeight)
        let trailing = emoji ? max(inset, min(76, available * 0.05, available - width - inset)) : inset
        let x = direction == .rightToLeft ? left + trailing : right - width - trailing
        return CGRect(x: x, y: bottom - height, width: width, height: height)
    }
}

private struct ComposerPanelLayer: View {
    let popup: ComposerPopup
    let composer: CGRect
    let size: CGSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareFeedback) private var feedback
    @State private var presence = UUID()

    var body: some View {
        let frame = ComposerPanelPlacement.frame(for: popup.panel, composer: composer, in: size, direction: direction)
        let colors = FlareColors.of(scheme, brand: brand)
        let emoji = popup.panel == .emoji
        let shape = RoundedRectangle(cornerRadius: emoji ? 15 : FlareSizes.radiusXl)
        ZStack {
            // A real button consumes the outside press even over a scroll view.
            Button(action: popup.dismiss) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            popup.content
                .frame(width: frame.width, height: frame.height)
                .background(colors.bgPrimary)
                .clipShape(shape)
                .overlay(shape.strokeBorder(colors.borderPrimary).allowsHitTesting(false))
                .shadow(color: .black.opacity(emoji ? 0.12 : 0.09), radius: emoji ? 16 : 15, y: emoji ? 8 : 6)
                .position(x: frame.midX, y: frame.midY)
                .accessibilityAddTraits(.isModal)
        }
        #if os(iOS)
        .background { FlareOutsideTapRegion(dismiss: popup.dismiss) }
        #endif
        .onAppear { feedback?.layerPresented(presence, kind: .modal) }
        .onDisappear { feedback?.layerDismissed(presence) }
        .overlay {
            if let feedback {
                Color.clear.allowsHitTesting(false)
                    .modifier(FlareToastLayer(feedback: feedback, presenter: .layer(presence)))
            }
        }
    }
}

struct ComposerPanelEscape: ViewModifier {
    var composing = false
    let dismiss: () -> Void

    func body(content: Content) -> some View {
        content
            .background { if !composing { FlareOverlayEscapeKey(escape: .close, perform: dismiss) } }
            .accessibilityAction(.escape, dismiss)
    }
}
