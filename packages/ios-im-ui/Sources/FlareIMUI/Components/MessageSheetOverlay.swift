import SwiftUI

/// The P5 panel shared by message actions and all general-purpose sheets.
/// Fitted content scrolls below the handle. Filled content owns its scrolling.
struct MessageSheetOverlay<Content: View>: View {
    private let fill: Bool
    private let maxHeight: CGFloat?
    private let maxHeightRatio: CGFloat
    private let dismissible: Bool
    @State private var locked = false
    @Environment(\.flareLayerVisible) private var visible
    private let onDismiss: () -> Void
    private let content: Content
    @State private var bodyHeight: CGFloat?
    @GestureState private var drag: CGFloat = .zero
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings

    init(fill: Bool = false, maxHeight: CGFloat? = nil,
         maxHeightRatio: CGFloat = FlareSizes.componentMessageSheetMaxHeightRatio, dismissible: Bool = true,
         onDismiss: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.fill = fill
        self.maxHeight = maxHeight
        self.maxHeightRatio = maxHeightRatio
        self.dismissible = dismissible
        self.onDismiss = onDismiss
        self.content = content()
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        GeometryReader { geometry in
            let cap = Self.panelLimit(available: geometry.size, requested: maxHeight, ratio: maxHeightRatio)
            let height = Self.panelHeight(fill: fill, measured: bodyHeight, cap: cap.height)
            ZStack(alignment: .bottom) {
                FlareOverlayScrim(color: colors.scrim, visible: visible, onTap: allowed ? onDismiss : nil)
                VStack(spacing: .zero) {
                    handle(colors)
                    bodyContent
                }
                .frame(width: cap.width, height: height, alignment: .top)
                .background {
                    // Extend the lower corners past the clipping edge. This
                    // keeps a square bottom on iOS 16 and under the home bar.
                    RoundedRectangle(cornerRadius: FlareSizes.componentMessageSheetRadius, style: .continuous)
                        .fill(colors.bgPrimary)
                        .padding(.bottom, -FlareSizes.componentMessageSheetRadius)
                        .clipped()
                        .ignoresSafeArea(.container, edges: .bottom)
                }
                .background(FlareOverlayEscapeKey(escape: allowed ? .close : .none, perform: close))
                .offset(y: visible ? drag : geometry.size.height)
                .onPreferenceChange(FlareLayerDismissDisabledKey.self) { locked = $0 }
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, close)
            }
        }
    }

    private var allowed: Bool {
        FlareOverlayRules.dismissAllowed(dismissible: dismissible, busy: false, locked: locked)
    }

    private func close() {
        if allowed { onDismiss() }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if fill {
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            ScrollView {
                content.frame(maxWidth: .infinity)
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: MessageSheetHeight.self, value: proxy.size.height)
                    })
            }
            .onPreferenceChange(MessageSheetHeight.self) { bodyHeight = $0 }
        }
    }

    static func panelLimit(available: CGSize, requested: CGFloat? = nil,
                           ratio: CGFloat = FlareSizes.componentMessageSheetMaxHeightRatio) -> CGSize {
        CGSize(width: min(available.width, FlareSizes.componentMessageSheetMaxWidth),
               height: FlareOverlayRules.maxHeight(requested: requested, available: available.height, ratio: ratio))
    }

    static func panelHeight(fill: Bool, measured: CGFloat?, cap: CGFloat) -> CGFloat {
        guard !fill, let measured else { return cap }
        return min(cap, FlareSizes.touchTargetMin + measured)
    }

    private func handle(_ colors: FlareColors) -> some View {
        Capsule()
            .fill(colors.borderHover)
            .frame(width: FlareSizes.componentMessageSheetHandleWidth,
                   height: FlareSizes.componentMessageSheetHandleHeight)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTargetMin)
            .contentShape(Rectangle())
            .gesture(DragGesture(coordinateSpace: .global)
                .updating($drag) { value, offset, _ in if allowed { offset = max(.zero, value.translation.height) } }
                .onEnded { value in
                    if value.translation.height >= FlareSizes.touchTargetMin { close() }
                })
            .onTapGesture(perform: close)
            .disabled(!allowed)
            .accessibilityLabel(strings.close)
            .accessibilityAddTraits(.isButton)
    }
}

private struct MessageSheetHeight: PreferenceKey {
    static let defaultValue: CGFloat = .zero
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
