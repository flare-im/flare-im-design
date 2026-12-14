import SwiftUI

/// Keyboard movement uses actionable rows in host order. A removed or disabled
/// selection falls back to the first remaining action.
enum NavigationRailMenuKey: CaseIterable, Hashable {
    case up, down, home, end, enter, escape

    enum Result: Equatable {
        case focus(String), select(String), dismiss
    }

    var equivalent: KeyEquivalent {
        switch self {
        case .up: return .upArrow
        case .down: return .downArrow
        case .home: return .home
        case .end: return .end
        case .enter: return .return
        case .escape: return .escape
        }
    }

    func resolve(items: [FlareActionItem], active: String?) -> Result? {
        let ids = items.filter { $0.enabled && $0.visible }.map(\.id)
        guard let first = ids.first, let last = ids.last else { return self == .escape ? .dismiss : nil }
        let index = ids.firstIndex { $0 == active }
        switch self {
        case .up: return .focus(ids[((index ?? 0) + ids.count - 1) % ids.count])
        case .down: return .focus(ids[((index ?? -1) + 1) % ids.count])
        case .home: return .focus(first)
        case .end: return .focus(last)
        case .enter: return .select(ids[index ?? ids.startIndex])
        case .escape: return .dismiss
        }
    }
}

struct NavigationRailMenu: View {
    var maxWidth = ActionMenuRules.maxWidth
    var layout: ActionMenuSurface.Layout = .rail
    @ObservedObject var slide: QuickMenuSlide
    let items: [FlareActionItem]
    let label: String
    let onDismiss: () -> Void
    let onSelect: (String) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @FocusState private var focused: String?
    @AccessibilityFocusState private var accessibilityFocus: String?
    @State private var highlighted: String?
    @ScaledMetric(relativeTo: .body) private var phoneSize: CGFloat = 17
    @ScaledMetric(relativeTo: .body) private var railSize = FlareSizes.fontSizeLg

    var preferredWidth: CGFloat {
        switch layout {
        case .quickPhone: return 168
        case .quickRail: return ActionMenuRules.minWidth
        default: return maxWidth
        }
    }

    func fitting(_ availableWidth: CGFloat) -> Self {
        var copy = self
        copy.maxWidth = max(.zero, min(maxWidth, availableWidth))
        return copy
    }

    var idealHeight: CGFloat {
        let sections = ActionMenuRules.sections(items)
        let rows = sections.reduce(0) { $0 + $1.count }
        return layout.height(rows: rows, sections: sections.count)
    }

    var rows: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let width = layout.quick ? min(preferredWidth, maxWidth) : nil
        return ActionMenuSurface.sheet(ActionMenuRules.sections(items), label: label, colors: colors,
                                       layout: layout, width: width, maxWidth: maxWidth) { item in
            row(item, colors: colors).id(item.id)
        }
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        return ScrollViewReader { proxy in
            ScrollView {
                rows.measureAnchoredMenu()
            }
            .onChange(of: highlighted) { id in
                if let id { proxy.scrollTo(id) }
            }
        }
        .background {
            if layout.quick {
                ActionMenuSurface.surface(layout, colors).measureQuickMenu()
            }
        }
        .onPreferenceChange(QuickMenuBounds.self) { bounds in
            guard slide.tracking, !bounds.viewport.isEmpty else { return }
            slide.measure(bounds.rows, viewport: bounds.viewport)
            if let release = slide.release { releaseSlide(at: release) }
        }
        .background { shortcuts }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onDismiss)
        .onAppear {
            if !layout.quick { handle(.home) }
            else if !slide.tracking { accessibilityFocus = items.first { $0.visible && $0.enabled }?.id }
        }
        .onChange(of: items) { _ in
            if !slide.tracking, highlighted != nil,
               !items.contains(where: { $0.visible && $0.enabled && $0.id == highlighted }) {
                handle(.home)
            }
        }
        .onChange(of: focused) { if let id = $0, !slide.tracking { highlighted = id } }
    }

    func releaseSlide(at point: CGPoint) {
        guard slide.tracking else { return }
        if let id = slide.finish(at: point, items: items) { onSelect(id) }
        else if !slide.tracking { onDismiss() }
    }

    private func row(_ item: FlareActionItem, colors: FlareColors) -> some View {
        let selected = (slide.tracking ? slide.highlighted : highlighted) == item.id && item.enabled
        let font = layout.quick ? (layout == .quickPhone ? phoneSize : railSize) : nil
        return ActionMenuSurface.row(item, colors, layout: layout, highlighted: selected, fontSize: font) {
            if !slide.tracking { onSelect(item.id) }
        }
            .focused($focused, equals: item.id)
            .accessibilityFocused($accessibilityFocus, equals: item.id)
            .background {
                if layout.quick && item.enabled { Color.clear.measureQuickMenu(id: item.id) }
                if selected {
                    RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
                        .fill(colors.bgSelected)
                        .overlay(alignment: .leading) {
                            if layout.quick {
                                Capsule().fill(colors.primaryText).frame(width: 3, height: FlareSizes.iconSizeMd)
                            }
                        }
                }
            }
            .onHover { inside in
                if !slide.tracking && inside && item.enabled { focus(item.id) }
                else if layout.quick && !inside && highlighted == item.id { highlighted = nil }
            }
    }

    /// The commands exist only while the menu is visible, including on iOS 16
    /// where SwiftUI does not yet offer onKeyPress.
    private var shortcuts: some View {
        ForEach(NavigationRailMenuKey.allCases, id: \.self) { key in
            Button { handle(key) } label: { EmptyView() }
                .keyboardShortcut(key.equivalent, modifiers: [])
                .frame(width: .zero, height: .zero)
                .opacity(.zero)
                .accessibilityHidden(true)
        }
    }

    private func focus(_ id: String) {
        highlighted = id
        focused = id
    }

    func handle(_ key: NavigationRailMenuKey) {
        guard !slide.tracking || key == .escape else { return }
        switch key.resolve(items: items, active: highlighted) {
        case .focus(let id):
            focus(id)
            accessibilityFocus = id
        case .select(let id): onSelect(id)
        case .dismiss: onDismiss()
        case nil: break
        }
    }
}
