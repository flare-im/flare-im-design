import SwiftUI

public extension View {
    /// Install on the chat pane containing the timeline and composer. Only the
    /// overlay consumes the trigger anchor. Opening it never resizes the timeline.
    func flareComposerPanelHost() -> some View {
        environment(\.composerPanelHosted, true)
            .overlayPreferenceValue(ComposerPopupKey.self) { popup in
                if let popup {
                    GeometryReader { proxy in
                        ComposerPanelLayer(popup: popup, trigger: proxy[popup.anchor], size: proxy.size)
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

    func body(content: Content) -> some View {
        if hosted {
            content
        } else {
            content.overlayPreferenceValue(ComposerPopupKey.self) { popup in
                if let popup {
                    GeometryReader { proxy in
                        let above = max(0, proxy.frame(in: .global).minY)
                        let size = CGSize(width: proxy.size.width, height: proxy.size.height + above)
                        ComposerPanelLayer(popup: popup, trigger: proxy[popup.anchor].offsetBy(dx: 0, dy: above), size: size)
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
    static func frame(for panel: ComposerPanel, trigger: CGRect, in size: CGSize) -> CGRect {
        let emoji = panel == .emoji
        let width = min(size.width, emoji ? FlareSizes.componentEmojiPanelWidth : FlareSizes.componentComposerPanelWidth)
        let bottom = min(size.height, max(0, trigger.minY))
        let height = min(bottom, emoji ? FlareSizes.componentEmojiPanelHeight : FlareComposerActionPanel.defaultDesktopHeight)
        let x = min(max(0, trigger.midX - width / 2), size.width - width)
        return CGRect(x: x, y: bottom - height, width: width, height: height)
    }
}

private struct ComposerPanelLayer: View {
    let popup: ComposerPopup
    let trigger: CGRect
    let size: CGSize
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareFeedback) private var feedback
    @State private var presence = UUID()

    var body: some View {
        let frame = ComposerPanelPlacement.frame(for: popup.panel, trigger: trigger, in: size)
        let colors = FlareColors.of(scheme, brand: brand)
        ZStack {
            // A real button consumes the outside press even over a scroll view.
            Button(action: popup.dismiss) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            popup.content
                .frame(width: frame.width, height: frame.height)
                .background(colors.bgElevated)
                .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusCard))
                .flareShadow(FlareShadows.of(scheme).md)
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
