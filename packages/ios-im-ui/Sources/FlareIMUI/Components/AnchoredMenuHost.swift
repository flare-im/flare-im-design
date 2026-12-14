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
        let quick = current?.menu.quickLayout != nil
        content
            .environment(\.anchoredMenuHost, $current)
            // Disabling the page also dims every button. Quick menus block hits
            // under the clear dismiss layer, keeping the initiating drag alive.
            .disabled(current != nil && !quick)
            .allowsHitTesting(!quick || current?.menu.tracking == true)
            .accessibilityHidden(current != nil)
            .overlay {
                if let current {
                    GeometryReader { proxy in
                        let origin = proxy.frame(in: .global).origin
                        AnchoredMenuLayer(menu: current.menu,
                                          trigger: current.trigger.offsetBy(dx: -origin.x, dy: -origin.y),
                                          size: proxy.size, safeArea: proxy.safeAreaInsets)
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
    var quickLayout: ActionMenuSurface.Layout? {
        if case .actions(let panel) = self, panel.layout.quick { return panel.layout }
        return nil
    }

    var tracking: Bool {
        if case .actions(let panel) = self { return panel.slide.tracking }
        return false
    }

    var preferredWidth: CGFloat {
        switch self {
        case .actions(let panel): return panel.preferredWidth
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
         direction: LayoutDirection, quick: ActionMenuSurface.Layout? = nil, safeArea: EdgeInsets = .init()) {
        let device = target != .actions
        let margin = device ? FlareSizes.spacingMd : FlareSizes.spacingSm
        let gap = device ? FlareSizes.spacingSm : FlareSizes.spacingXs
        if let quick {
            let rail = quick == .quickRail
            let rtl = direction == .rightToLeft
            let left = margin + (rtl ? safeArea.trailing : safeArea.leading)
            let right = size.width - margin - (rtl ? safeArea.leading : safeArea.trailing)
            let railWidth = rail ? FlareSizes.navigationRailWidth : 0
            let width = min(ideal.width, max(0, right - left - railWidth))
            let top = max(margin + safeArea.top, rail ? 0 : trigger.maxY + gap)
            let bottom = size.height - margin - safeArea.bottom
            let height = min(ideal.height, max(0, bottom - top))
            let edge = rtl ? right - railWidth - width : left + railWidth
            let end = rtl ? trigger.minX : trigger.maxX - width
            let x = rail ? edge : max(left, min(end, right - width))
            let y = rail ? max(top, min(trigger.minY + gap, bottom - height)) : top
            frame = CGRect(x: x, y: y, width: width, height: height)
            return
        }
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
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        // An unmeasured sibling (the viewport background or shortcuts) must
        // not erase the scroll content's intrinsic size.
        let size = nextValue()
        if size != .zero { value = size }
    }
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
    var safeArea: EdgeInsets = .init()
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareFeedback) private var feedback
    @State private var presence = UUID()
    @State private var measured: CGSize?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        let quick = menu.quickLayout
        let fitsLabels = menu.target == .actions && quick == nil
        let width = fitsLabels ? measured?.width ?? menu.preferredWidth : menu.preferredWidth
        let ideal = CGSize(width: width, height: measured?.height ?? menu.idealHeight)
        let frame = AnchoredMenuPlacement(target: menu.target, trigger: trigger, size: size,
                                          ideal: ideal, direction: direction, quick: quick, safeArea: safeArea).frame
        let animate = quick != nil && !menu.tracking && !reduceMotion
        // Global trigger and pointer coordinates are physical. SwiftUI positions
        // views relative to the leading edge, including in right-to-left layouts.
        let centerX = quick != nil && direction == .rightToLeft ? size.width - frame.midX : frame.midX
        ZStack {
            Button(action: menu.dismiss) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            panel(frame)
                .frame(width: frame.width, height: frame.height)
                .clipped()
                .onPreferenceChange(AnchoredMenuSizeKey.self) { if $0 != .zero { measured = $0 } }
                .flareShadow(FlareShadows.of(scheme).lg)
                .scaleEffect(animate && !expanded ? 0.965 : 1,
                             anchor: quick == .quickRail ? .topLeading : .topTrailing)
                .opacity(animate && !expanded ? 0 : 1)
                .onAppear {
                    if animate { withAnimation(.timingCurve(0.2, 0.7, 0.2, 1, duration: 0.14)) { expanded = true } }
                }
                .position(x: centerX, y: frame.midY)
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
            if panel.layout.quick {
                panel.fitting(frame.width)
                    .clipShape(RoundedRectangle(cornerRadius: panel.layout.radius))
            } else {
                panel.fitting(size.width - FlareSizes.spacingSm * 2)
                    .fixedSize(horizontal: true, vertical: false)
                    .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusLg))
            }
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
