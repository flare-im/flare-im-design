import SwiftUI

/// One focus target per trigger, including the two device keys on the same control bar.
enum AnchoredMenuTarget: Hashable {
    case actions
    case devices(FlareCallDeviceKind)
}

struct AnchoredMenuControl {
    @Binding var selected: AnchoredMenuTarget?
    let restoreFocus: (AnchoredMenuTarget) -> Void

    func open(_ target: AnchoredMenuTarget) { selected = target }

    func dismiss(_ target: AnchoredMenuTarget) {
        guard selected == target else { return }
        selected = nil
        restoreFocus(target)
    }
}

enum AnchoredMenuContent {
    case actions(NavigationRailMenu)
    case devices(FlareCallDeviceKind, AnyView, dismiss: () -> Void)

    var target: AnchoredMenuTarget {
        switch self {
        case .actions: return .actions
        case .devices(let kind, _, _): return .devices(kind)
        }
    }

    var dismiss: () -> Void {
        switch self {
        case .actions(let panel): return panel.onDismiss
        case .devices(_, _, let close): return close
        }
    }

    var changes: [FlareActionItem] {
        if case .actions(let panel) = self { return panel.items }
        return []
    }
}

private struct AnchoredMenuPresentation {
    let owner: UUID
    let trigger: CGRect
    let menu: AnchoredMenuContent
}

private enum AnchoredMenuHostKey: EnvironmentKey {
    static let defaultValue: Binding<AnchoredMenuPresentation?>? = nil
}

private extension EnvironmentValues {
    var anchoredMenuHost: Binding<AnchoredMenuPresentation?>? {
        get { self[AnchoredMenuHostKey.self] }
        set { self[AnchoredMenuHostKey.self] = newValue }
    }
}

extension View {
    /// Mounted outside scrolling and navigation containers by the feedback host and each kit layer.
    func flareAnchoredMenuHost() -> some View {
        modifier(AnchoredMenuHost())
    }
}

private struct AnchoredMenuHost: ViewModifier {
    @State private var current: AnchoredMenuPresentation?

    func body(content: Content) -> some View {
        content
            .environment(\.anchoredMenuHost, $current)
            .disabled(current != nil)
            .accessibilityHidden(current != nil)
            .overlay {
                if let current {
                    GeometryReader { proxy in
                        let origin = proxy.frame(in: .global).origin
                        AnchoredMenuLayer(menu: current.menu,
                                          trigger: current.trigger.offsetBy(dx: -origin.x, dy: -origin.y),
                                          size: proxy.size)
                            .id(current.owner)
                    }
                }
            }
    }
}

/// Use the nearest host, even through a pushed navigation destination. Reposition while scrolling
/// or resizing, and take the menu down when its row, page or tab leaves.
struct AnchoredMenuTrigger: ViewModifier {
    let menu: AnchoredMenuContent?
    @State private var owner = UUID()
    @Environment(\.anchoredMenuHost) private var host
    @Environment(\.flareDestinationActive) private var active

    func body(content: Content) -> some View {
        content.overlay {
            if let menu, active {
                if let host {
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .global)
                        Color.clear
                            .allowsHitTesting(false)
                            .onAppear { publish(menu, frame: frame, in: host) }
                            .onChange(of: frame) { publish(menu, frame: $0, in: host) }
                            .onChange(of: menu.changes) { _ in publish(menu, frame: frame, in: host) }
                            .onDisappear {
                                if host.wrappedValue?.owner == owner { host.wrappedValue = nil }
                            }
                    }
                } else {
                    standalone(menu)
                }
            }
        }
        .onChange(of: active) { if !$0 { menu?.dismiss() } }
        .onDisappear { menu?.dismiss() }
    }

    private func publish(_ menu: AnchoredMenuContent, frame: CGRect, in host: Binding<AnchoredMenuPresentation?>) {
        if let previous = host.wrappedValue, previous.owner != owner { previous.menu.dismiss() }
        host.wrappedValue = AnchoredMenuPresentation(owner: owner, trigger: frame, menu: menu)
    }

    /// Standalone controls outside a feedback host can still open and close their own menu.
    @ViewBuilder private func standalone(_ menu: AnchoredMenuContent) -> some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            let width = max(frame.maxX, menu.preferredWidth + FlareSizes.spacingMd * 2)
            let above = max(.zero, frame.minY)
            let height = above + frame.height + menu.idealHeight + FlareSizes.spacingMd
            let size = CGSize(width: width, height: height)
            AnchoredMenuLayer(menu: menu, trigger: frame, size: size)
                .frame(width: width, height: height)
                .offset(x: -frame.minX, y: -above)
                #if os(iOS)
                .background(FlareOutsideTapRegion(dismiss: menu.dismiss)
                    .frame(width: width, height: height)
                    .offset(x: -frame.minX, y: -above))
                #endif
        }
    }
}

private extension AnchoredMenuContent {
    var preferredWidth: CGFloat {
        switch self {
        case .actions: return ActionMenuRules.maxWidth
        case .devices: return FlareSizes.componentCallDevicePanelWidth
        }
    }

    var idealHeight: CGFloat {
        switch self {
        case .actions(let panel): return panel.idealHeight
        case .devices: return FlareSizes.touchTarget
        }
    }
}

/// Flutter ActionMenu aligns to the trailing edge and flips when needed. Device lists
/// are centred over their own key, with room to scroll in a short call window.
struct AnchoredMenuPlacement {
    let frame: CGRect

    init(target: AnchoredMenuTarget, trigger: CGRect, size: CGSize, ideal: CGSize,
         direction: LayoutDirection) {
        let device = target != .actions
        let margin = device ? FlareSizes.spacingMd : FlareSizes.spacingSm
        let gap = device ? FlareSizes.spacingSm : FlareSizes.spacingXs
        let width = min(ideal.width, max(.zero, size.width - margin * 2))
        let heightLimit = max(.zero, size.height - margin * 2)
        let above = trigger.minY - gap - margin
        let below = size.height - margin - trigger.maxY - gap
        let side = device ? above : max(above, below)
        let cap = side >= FlareSizes.touchTarget ? min(heightLimit, side) : heightLimit
        let height = min(ideal.height, cap)
        let placeBelow = !device && (height <= below || (height > above && below >= above))
        let y = placeBelow ? trigger.maxY + gap : trigger.minY - gap - height
        let end = direction == .rightToLeft ? trigger.minX : trigger.maxX - width
        let x = device ? trigger.midX - width / 2 : end
        frame = CGRect(x: max(margin, min(x, size.width - margin - width)),
                       y: max(margin, min(y, size.height - margin - height)),
                       width: width, height: height)
    }
}

struct AnchoredMenuSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

extension View {
    func measureAnchoredMenu() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: AnchoredMenuSizeKey.self, value: proxy.size)
        })
    }
}

struct AnchoredMenuLayer: View {
    let menu: AnchoredMenuContent
    let trigger: CGRect
    let size: CGSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareFeedback) private var feedback
    @State private var presence = UUID()
    @State private var measured: CGSize?

    var body: some View {
        let width = menu.target == .actions ? measured?.width ?? menu.preferredWidth : menu.preferredWidth
        let ideal = CGSize(width: width, height: measured?.height ?? menu.idealHeight)
        let frame = AnchoredMenuPlacement(target: menu.target, trigger: trigger, size: size,
                                          ideal: ideal, direction: direction).frame
        ZStack {
            Button(action: menu.dismiss) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            panel(frame)
                .frame(width: frame.width, height: frame.height)
                .clipped()
                .onPreferenceChange(AnchoredMenuSizeKey.self) { if $0 != .zero { measured = $0 } }
                .flareShadow(FlareShadows.of(scheme).lg)
                .position(x: frame.midX, y: frame.midY)
        }
        .onAppear { feedback?.layerPresented(presence, kind: .modal) }
        .onDisappear { feedback?.layerDismissed(presence) }
        .overlay {
            if let feedback {
                Color.clear.allowsHitTesting(false)
                    .modifier(FlareToastLayer(feedback: feedback, presenter: .layer(presence)))
            }
        }
    }

    @ViewBuilder private func panel(_ frame: CGRect) -> some View {
        switch menu {
        case .actions(let panel):
            panel.fitting(size.width - FlareSizes.spacingSm * 2)
                .fixedSize(horizontal: true, vertical: false)
                .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusLg))
        case .devices(_, let picker, let close):
            let colors = FlareColors.of(.dark, brand: brand)
            ScrollView {
                picker.frame(maxWidth: .infinity).measureAnchoredMenu()
            }
            .frame(width: frame.width, height: frame.height)
            .environment(\.colorScheme, .dark)
            .background(colors.callPopover)
            .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusCard))
            .background(FlareOverlayEscapeKey(escape: .close, perform: close))
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, close)
        }
    }
}
