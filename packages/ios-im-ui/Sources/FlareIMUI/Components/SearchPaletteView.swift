import SwiftUI

/// Align with the outside of the rail. Keep the results viewport stable as typing changes its content.
enum SearchPaletteLayout {
    static func frame(in window: CGSize) -> CGRect {
        let narrow = window.width < 465
        let leading = narrow ? 6 : FlareSizes.navigationRailWidth + FlareSizes.spacingSm
        let width = min(FlareSizes.componentGlobalSearchPanelWidth, max(0, window.width - leading - (narrow ? 6 : 10)))
        let top = max(8, min(62, window.height * 0.08))
        let height = min(504, max(0, window.height - top - 8))
        return CGRect(x: leading, y: top, width: width, height: height)
    }
}

/// The rail's search panel. An outside click dismisses it without visually dimming the app.
private struct SearchPaletteView<Content: View>: View {
    let close: () -> Void
    @ViewBuilder let content: Content
    @State private var locked = false
    @Environment(\.flareLayerVisible) private var visible
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareAppStrings) private var strings

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusXl)
        GeometryReader { proxy in
            let frame = SearchPaletteLayout.frame(in: proxy.size)
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).onTapGesture { if !locked { close() } }
                    .accessibilityHidden(true)
                if visible {
                    content
                        .environment(\.flareInOverlaySurface, true)
                        .frame(width: frame.width, height: frame.height)
                        .background(colors.bgPrimary)
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(colors.borderPrimary, lineWidth: 1).allowsHitTesting(false))
                        .background {
                            shape.inset(by: scheme == .dark ? 0 : 10).fill(colors.bgPrimary)
                                .shadow(color: scheme == .dark ? .black.opacity(0.4) : colors.textPrimary.opacity(0.2),
                                        radius: scheme == .dark ? 25 : 21, y: scheme == .dark ? 14 : 12)
                        }
                        .shadow(color: colors.textPrimary.opacity(scheme == .dark ? 0 : 0.04), radius: 4, y: 2)
                        .background(FlareOverlayEscapeKey(escape: locked ? .none : .close, perform: close))
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(strings.searchAriaLabel)
                        .accessibilityAddTraits(.isModal)
                        .accessibilityAction(.escape) { if !locked { close() } }
                        .offset(x: frame.minX, y: frame.minY)
                        .transition(.opacity)
                }
            }
        }
        .onPreferenceChange(FlareLayerDismissDisabledKey.self) { locked = $0 }
    }
}

private struct SearchPalettePresenter<Panel: View>: ViewModifier {
    @Binding var presented: Bool
    let onDismiss: (() -> Void)?
    let panel: () -> Panel
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content.modifier(FlareLayerPresenter(
            isPresented: $presented, presence: id, coverKind: .modal, registers: true,
            compact: nil, allowsPush: false, resolve: { _ in .cover }, onDismiss: onDismiss,
            sheetLayer: { EmptyView() },
            coverLayer: { SearchPaletteView(close: { presented = false }, content: panel) },
            pushLayer: { EmptyView() }
        ))
    }
}

public extension View {
    /// Present a ``SearchPanelView`` in its wide `.palette` layout above the shell.
    func flareSearchPalette<Content: View>(
        isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(SearchPalettePresenter(presented: isPresented, onDismiss: onDismiss, panel: content))
    }
}
