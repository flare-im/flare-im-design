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
        let index = ids.firstIndex { $0 == active } ?? ids.startIndex
        switch self {
        case .up: return .focus(index == ids.startIndex ? last : ids[index - 1])
        case .down: return .focus(ids[index] == last ? first : ids[index + 1])
        case .home: return .focus(first)
        case .end: return .focus(last)
        case .enter: return .select(ids[index])
        case .escape: return .dismiss
        }
    }
}

struct NavigationRailMenu: View {
    var maxWidth = ActionMenuRules.maxWidth
    let items: [FlareActionItem]
    let label: String
    let onDismiss: () -> Void
    let onSelect: (String) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @FocusState private var focused: String?
    @AccessibilityFocusState private var accessibilityFocus: String?
    @State private var highlighted: String?

    func fitting(_ availableWidth: CGFloat) -> Self {
        var copy = self
        copy.maxWidth = max(.zero, min(maxWidth, availableWidth))
        return copy
    }

    var idealHeight: CGFloat {
        let sections = ActionMenuRules.sections(items)
        let rows = sections.reduce(0) { $0 + $1.count }
        return CGFloat(rows) * FlareSizes.touchTarget + CGFloat(max(0, sections.count - 1))
    }

    var rows: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        return ActionMenuSurface.sheet(ActionMenuRules.sections(items), label: label, colors: colors, maxWidth: maxWidth) { item in
            row(item, colors: colors).id(item.id)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                rows.measureAnchoredMenu()
            }
            .onChange(of: highlighted) { id in
                if let id { proxy.scrollTo(id) }
            }
        }
        .background { shortcuts }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onDismiss)
        .onAppear { handle(.home) }
        .onChange(of: items) { _ in
            if !items.contains(where: { $0.visible && $0.enabled && $0.id == highlighted }) {
                handle(.home)
            }
        }
        .onChange(of: focused) { if let id = $0 { highlighted = id } }
    }

    private func row(_ item: FlareActionItem, colors: FlareColors) -> some View {
        ActionMenuSurface.row(item, colors, labelSize: FlareSizes.fontSizeLg) { onSelect(item.id) }
            .focused($focused, equals: item.id)
            .accessibilityFocused($accessibilityFocus, equals: item.id)
            .background {
                if item.id == highlighted && item.enabled {
                    RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
                        .fill(colors.bgSelected)
                }
            }
            .onHover { inside in
                if inside && item.enabled { focus(item.id) }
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
