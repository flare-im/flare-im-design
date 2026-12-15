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
    private let searchPresented: Bool
    private let searchAccessibilityLabel: String?
    private let items: [FlareActionItem]
    @Binding private var menuPresented: Bool
    private let onProfile: () -> Void
    private let onSearch: () -> Void
    private let onSelect: (String) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @State private var hovered: NavigationRailControl?
    @State private var slide = QuickMenuSlide()
    @FocusState private var focused: NavigationRailControl?
    @AccessibilityFocusState private var accessibilityFocus: NavigationRailControl?

    public init(userId: String, displayName: String, avatarURL: String? = nil,
                newLabel: String, searchLabel: String, items: [FlareActionItem],
                menuPresented: Binding<Bool>, searchFocusRequest: Int = 0,
                searchPresented: Bool = false, searchAccessibilityLabel: String? = nil,
                onProfile: @escaping () -> Void,
                onSearch: @escaping () -> Void, onSelect: @escaping (String) -> Void) {
        self.userId = userId
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.newLabel = newLabel
        self.searchLabel = searchLabel
        self.searchFocusRequest = searchFocusRequest
        self.searchPresented = searchPresented
        self.searchAccessibilityLabel = searchAccessibilityLabel
        self.items = items
        self._menuPresented = menuPresented
        self.onProfile = onProfile
        self.onSearch = onSearch
        self.onSelect = onSelect
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let plain = FlarePressStyle(fill: .clear, pressed: colors.bgHover)
        let shape = AnyShape(RoundedRectangle(cornerRadius: FlareSizes.radiusCard))
        let create = FlarePressStyle(fill: .clear, pressed: colors.bgTertiary, hover: colors.bgHover, shape: shape)
        let search = FlarePressStyle(fill: searchPresented ? colors.bgTertiary : .clear, pressed: colors.bgTertiary, shape: shape)
        let hasItems = items.contains(where: \.visible)
        VStack(spacing: FlareSizes.spacing2xs) {
            control(.profile, label: displayName, style: plain, action: onProfile) {
                AvatarView(userId: userId, displayName: displayName, avatarURL: avatarURL,
                           size: FlareSizes.avatarSize)
                    .overlay(Circle().strokeBorder(colors.textPrimary.opacity(0.05), lineWidth: 1))
            }
            .padding(.bottom, FlareSizes.spacing2xs)
            control(.new, label: newLabel, style: create, action: { menuPresented.toggle() }) {
                FlareNewActionIcon(diameter: FlareSizes.navigationRailNewSize)
            }
            .modifier(QuickMenuGesture(panel: quickMenu) { menuPresented = true })
            .disabled(!hasItems)
            .id(NavigationRailControl.new)
            control(.search, label: searchLabel, style: search, action: onSearch) {
                FlareIconImage(name: "search", size: FlareSizes.iconSizeLg, weight: .medium)
                    .foregroundColor(searchPresented ? colors.textPrimary : colors.textSecondary)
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
        .accessibilityLabel(key == .search ? searchAccessibilityLabel ?? label : label)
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
        if searchPresented { return nil }
        if menuPresented {
            guard key == .new, items.contains(where: \.visible) else { return nil }
            return .menu(quickMenu)
        }
        return key != .new && (hovered ?? focused) == key ? .tip(label) : nil
    }

    private var quickMenu: NavigationRailMenu {
        NavigationRailMenu(layout: .quickRail, slide: slide, items: items, label: newLabel,
                           onDismiss: dismissMenu) { id in
            guard menuPresented else { return }
            slide.cancel()
            menuPresented = false
            onSelect(id)
        }
    }

    private func dismissMenu() {
        slide.cancel()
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
                    NavigationRailOverlay(trigger: geometry[anchor], size: geometry.size,
                                          safeArea: geometry.safeAreaInsets, popup: content)
                }
                .allowsHitTesting(content.interactive)
            }
        }
    }
}

private struct NavigationRailOverlay: View {
    let trigger: CGRect
    let size: CGSize
    let safeArea: EdgeInsets
    let popup: NavigationRailPopup
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let x = FlareSizes.navigationRailWidth + FlareSizes.spacingSm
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
            AnchoredMenuLayer(menu: .actions(menu), trigger: trigger, size: size, safeArea: safeArea)
        }
    }
}

/// Solid plus glyph shared by the New trigger in both navigation layouts.
public struct FlareNewActionIcon: View {
    private let diameter: CGFloat
    @Environment(\.flareControlMetrics) private var controls
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init(diameter: CGFloat = FlareSizes.componentHeaderNewSize) { self.diameter = diameter }

    public var body: some View {
        let phone = controls.phone && diameter == FlareSizes.componentHeaderNewSize
        let target = phone ? FlareSizes.touchTarget : FlareSizes.touchTargetMin
        FlareIconImage(name: "add", size: phone ? controls.glyph : FlareSizes.iconSizeMd, weight: .semibold)
            .foregroundColor(.white)
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(FlareColors.of(scheme, brand: brand).primary))
            .frame(minWidth: target, minHeight: target)
            .contentShape(Rectangle())
    }
}
