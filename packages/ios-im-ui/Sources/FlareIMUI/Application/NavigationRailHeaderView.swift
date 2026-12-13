import SwiftUI

enum NavigationRailControl: Hashable {
    case profile, new, search
}

/// Lets the scrollable rail reveal the menu's anchor when opened with a shortcut.
struct NavigationRailMenuPresentedKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        if nextValue() { value = true }
    }
}

/// The identity and global tools for the wide navigation of ``IMAppKitView``.
/// The host supplies localized labels (including the search shortcut), actions in display
/// order, and a binding so the New shortcut opens the very same menu as the button.
public struct NavigationRailHeaderView: View {
    private let userId: String
    private let displayName: String
    private let avatarURL: String?
    private let newLabel: String
    private let searchLabel: String
    private let searchFocusRequest: Int
    private let items: [FlareActionItem]
    @Binding private var menuPresented: Bool
    private let onProfile: () -> Void
    private let onSearch: () -> Void
    private let onSelect: (String) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @State private var hovered: NavigationRailControl?
    @FocusState private var focused: NavigationRailControl?
    @AccessibilityFocusState private var accessibilityFocus: NavigationRailControl?

    public init(userId: String, displayName: String, avatarURL: String? = nil,
                newLabel: String, searchLabel: String, items: [FlareActionItem],
                menuPresented: Binding<Bool>, searchFocusRequest: Int = 0,
                onProfile: @escaping () -> Void,
                onSearch: @escaping () -> Void, onSelect: @escaping (String) -> Void) {
        self.userId = userId
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.newLabel = newLabel
        self.searchLabel = searchLabel
        self.searchFocusRequest = searchFocusRequest
        self.items = items
        self._menuPresented = menuPresented
        self.onProfile = onProfile
        self.onSearch = onSearch
        self.onSelect = onSelect
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let plain = FlarePressStyle(fill: .clear, pressed: colors.bgHover)
        let create = FlarePressStyle(fill: colors.primary, pressed: colors.primaryActive,
                                     size: FlareSizes.navigationRailNewSize, hover: colors.primaryHover)
        let hasItems = items.contains(where: \.visible)
        VStack(spacing: FlareSizes.spacingXs) {
            control(.profile, label: displayName, style: plain, action: onProfile) {
                AvatarView(userId: userId, displayName: displayName, avatarURL: avatarURL,
                           size: FlareSizes.avatarSize)
            }
            control(.new, label: newLabel, style: create, action: { menuPresented = true }) {
                FlareIconImage(name: "add", size: FlareSizes.iconSizeMd, weight: .semibold)
                    .foregroundColor(colors.messageOutgoingForeground)
            }
            .disabled(!hasItems)
            .id(NavigationRailControl.new)
            control(.search, label: searchLabel, style: plain, action: onSearch) {
                FlareIconImage(name: "search", size: FlareSizes.iconSizeMd)
                    .foregroundColor(colors.textSecondary)
            }
        }
        .preference(key: NavigationRailMenuPresentedKey.self, value: menuPresented && hasItems)
        .onChange(of: menuPresented && !hasItems) { unavailable in
            if unavailable { menuPresented = false }
        }
        .onChange(of: focused) { _ in hovered = nil }
        .onChange(of: searchFocusRequest) { _ in
            focused = .search
            accessibilityFocus = .search
        }
        .onDisappear { if menuPresented { menuPresented = false } }
    }

    private func control<Label: View>(_ key: NavigationRailControl, label: String,
                                      style: FlarePressStyle, action: @escaping () -> Void,
                                      @ViewBuilder content: () -> Label) -> some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let popup = popup(for: key, label: label)
        return Button(action: action) {
            content()
                .frame(width: FlareSizes.touchTarget, height: FlareSizes.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(style)
        .accessibilityLabel(label)
        .accessibilityFocused($accessibilityFocus, equals: key)
        .focused($focused, equals: key)
        .flareFocusRing(focused == key, cornerRadius: FlareSizes.radiusFull, color: colors.borderSelected)
        .onHover { inside in
            if inside { hovered = key }
            else if hovered == key { hovered = nil }
        }
        .anchorPreference(key: NavigationRailPopupKey.self, value: .bounds) { anchor in
            popup.map { (anchor, $0) }
        }
    }

    private func popup(for key: NavigationRailControl, label: String) -> NavigationRailPopup? {
        if menuPresented {
            guard key == .new, items.contains(where: \.visible) else { return nil }
            return .menu(NavigationRailMenu(items: items, label: label, onDismiss: dismissMenu) { id in
                menuPresented = false
                onSelect(id)
            })
        }
        return key != .new && (hovered ?? focused) == key ? .tip(label) : nil
    }

    private func dismissMenu() {
        menuPresented = false
        hovered = nil
        focused = .new
        accessibilityFocus = .new
    }
}

private enum NavigationRailPopup {
    case tip(String)
    case menu(NavigationRailMenu)

    var interactive: Bool {
        if case .menu = self { return true }
        return false
    }
}

private struct NavigationRailPopupKey: PreferenceKey {
    typealias Value = (Anchor<CGRect>, NavigationRailPopup)?
    static var defaultValue: Value { nil }
    static func reduce(value: inout Value, nextValue: () -> Value) {
        if let popup = nextValue() { value = popup }
    }
}

extension View {
    /// Position the popup above the whole shell, outside the scrolling rail's clip.
    func flareNavigationRailOverlay() -> some View {
        overlayPreferenceValue(NavigationRailPopupKey.self) { popup in
            if let (anchor, content) = popup {
                GeometryReader { geometry in
                    NavigationRailOverlay(trigger: geometry[anchor], size: geometry.size, popup: content)
                }
                .allowsHitTesting(content.interactive)
            }
        }
    }
}

private struct NavigationRailOverlay: View {
    let trigger: CGRect
    let size: CGSize
    let popup: NavigationRailPopup
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let x = trigger.maxX + FlareSizes.spacingMd
        switch popup {
        case .tip(let label):
            Text(label)
                .font(.system(size: FlareSizes.fontSizeSm))
                .foregroundColor(colors.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: ActionMenuRules.maxWidth, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.vertical, FlareSizes.spacingXs)
                .padding(.horizontal, FlareSizes.spacingSm)
                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusSm).fill(colors.bgElevated))
                .flareShadow(FlareShadows.of(scheme).md)
                .frame(height: trigger.height)
                .offset(x: x, y: trigger.minY)
                .accessibilityHidden(true)
        case .menu(let menu):
            let height = min(menu.idealHeight, size.height)
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle())
                    .onTapGesture(perform: menu.onDismiss)
                    .accessibilityHidden(true)
                menu
                    .frame(height: height)
                    .fixedSize(horizontal: true, vertical: false)
                    .flareShadow(FlareShadows.of(scheme).md)
                    .offset(x: x, y: min(max(.zero, trigger.minY), size.height - height))
            }
        }
    }
}
