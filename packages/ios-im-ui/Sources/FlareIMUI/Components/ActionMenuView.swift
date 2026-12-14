import SwiftUI

/// One entry of an ``ActionMenuView``, in the kit's action vocabulary — the fields
/// ``ConversationHeaderAction`` uses — so a header action and a menu entry are described the same way.
public struct FlareActionItem: Identifiable, Hashable, Sendable {
    /// Reported through the menu's `onSelect` when the item is chosen.
    public let id: String
    public let label: String
    /// Semantic kit icon name (one of ``flareIconNames``, or an action alias: `audioCall`, `videoCall`,
    /// `addMember`, `details`), drawn as its SF Symbol.
    public let icon: String?
    /// Items of one group sit in one section of the menu (see ``ActionMenuView`` for the rule).
    public let group: String?
    /// False leaves the item out of the menu entirely.
    public let visible: Bool
    /// False keeps the item visible but dimmed: announced as disabled, it never reports.
    public let enabled: Bool
    /// Compact text after the label (a count, a shortcut).
    public let badge: String?
    /// The item's name for assistive technology, in place of its label.
    public let accessibilityLabel: String?
    /// Why the item is disabled: its second line while `enabled` is false.
    public let disabledReason: String?
    /// Non-nil makes the item checkable: a check while true, exposed as the selected state.
    public let pressed: Bool?
    /// A destructive item: label and icon in the error colour.
    public let danger: Bool

    public init(
        id: String,
        label: String,
        icon: String? = nil,
        group: String? = nil,
        visible: Bool = true,
        enabled: Bool = true,
        badge: String? = nil,
        accessibilityLabel: String? = nil,
        disabledReason: String? = nil,
        pressed: Bool? = nil,
        danger: Bool = false
    ) {
        self.id = id; self.label = label; self.icon = icon; self.group = group
        self.visible = visible; self.enabled = enabled; self.badge = badge
        self.accessibilityLabel = accessibilityLabel; self.disabledReason = disabledReason
        self.pressed = pressed; self.danger = danger
    }
}

/// A menu of host actions opened from `label`. Spec: ActionMenu (`ActionMenuView`).
///
/// Drawn by the kit rather than on the system pull-down `Menu`: UIKit gives its menu a ~250pt
/// minimum width, so three two-character actions filled well over half a phone screen, and no
/// amount of styling on this side could narrow it. The other three kits draw their own and size
/// it to the content, so this one was the odd one out on every screen that has a "+".
/// Width is the content's, clamped to [``ActionMenuRules/minWidth``, ``ActionMenuRules/maxWidth``]
/// — the same numbers the Android/Flutter/Vue menus use.
///
/// The rules every platform shares:
/// - Host order is kept, also when the menu opens upward.
/// - A new section starts before an item whose `group` is set and differs from the last group
///   seen; an item without a group stays in the current section. Put destructive items in their
///   own group.
/// - Choosing an enabled item closes the menu, then reports its id through `onSelect`. A disabled
///   item stays visible with its `disabledReason` as the second line, is announced as disabled and
///   never reports.
/// - A `pressed` item is checkable: a check while true, which VoiceOver reads as selected.
/// - A `danger` item is destructive (label and icon in the error colour).
/// - `accessibilityLabel` names the trigger. `title` overrides that label for the open menu.
///   Invisible items are left out, and a menu with no visible
///   item never opens: only `label` is drawn.
public struct ActionMenuView<Label: View>: View {
    /// Quick actions open below the trigger, with direct slide selection.
    public enum Presentation { case anchored, quick, actions, options }
    let presentation: Presentation
    @State private var showingSheet = false
    @State private var pending: String?
    @State private var layer = UUID()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings
    private let items: [FlareActionItem]
    private let accessibilityLabel: String
    private let title: String
    private let onSelect: (String) -> Void
    private let label: Label

    public init(items: [FlareActionItem], accessibilityLabel: String, title: String? = nil,
                presentation: Presentation = .anchored,
                onSelect: @escaping (String) -> Void,
                @ViewBuilder label: () -> Label) {
        self.presentation = presentation
        self.title = title ?? accessibilityLabel
        self.items = items; self.accessibilityLabel = accessibilityLabel
        self.onSelect = onSelect; self.label = label()
    }

    @State private var selected: AnchoredMenuTarget?
    @State private var slide = QuickMenuSlide()
    @FocusState private var focused: Bool
    @AccessibilityFocusState private var accessibilityFocus: Bool

    public var body: some View {
        let control = AnchoredMenuControl(selected: $selected) { _ in
            DispatchQueue.main.async {
                guard selected == nil else { return }
                focused = true
                accessibilityFocus = true
            }
        }
        if items.contains(where: \.visible) {
            if presentation == .quick {
                trigger(control)
                    .modifier(QuickMenuGesture(panel: panel(control)) { control.open(.actions) })
            } else if presentation == .anchored {
                trigger(control)
            } else {
                sheetButton
            }
        } else {
            label.accessibilityLabel(accessibilityLabel)
                .onAppear { selected = nil }
        }
    }

    private var sheetButton: some View {
        Button { showingSheet = true } label: { label }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)
            .modifier(FlareLayerPresenter(
                isPresented: $showingSheet, presence: layer, coverKind: .modalFromBottomSheet,
                registers: true, compact: nil, allowsPush: false,
                resolve: { FlareOverlayRules.sheetForm(.auto, compact: $0) },
                onDismiss: {
                    guard let id = pending else { return }
                    pending = nil
                    if items.contains(where: { $0.id == id && $0.visible && $0.enabled }) { onSelect(id) }
                },
                sheetLayer: {
                    MessageSheetOverlay(appearance: .actions, onDismiss: { showingSheet = false }) { sheetRows }
                },
                coverLayer: {
                    ModalView(title: title, titleHidden: true, showClose: false,
                              onClose: { showingSheet = false }) { sheetRows }
                },
                pushLayer: { EmptyView() }
            ))
    }

    var sheetRows: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        return VStack(spacing: 0) {
            ScreenHeaderView(title: title, actions: {
                IconButtonView(icon: "close", accessibilityLabel: strings.close) { showingSheet = false }
            })
            ActionMenuSurface.rows(ActionMenuRules.sections(items), colors: colors, layout: .sheet) { item in
                ActionMenuSurface.row(item, colors, layout: .sheet, submenu: presentation == .actions) {
                    pending = item.id
                    showingSheet = false
                }
            }
        }
        .padding(.bottom, 16)
    }

    func trigger(_ control: AnchoredMenuControl) -> some View {
        Button {
            if control.selected == .actions { control.dismiss(.actions) }
            else { control.open(.actions) }
        } label: {
            if presentation == .quick { label.quickMenuTrigger() }
            else { label }
        }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(.isButton)
            .focused($focused)
            .accessibilityFocused($accessibilityFocus)
            .modifier(AnchoredMenuTrigger(menu: control.selected == .actions ? .actions(panel(control)) : nil))
    }

    func panel(_ control: AnchoredMenuControl) -> NavigationRailMenu {
        NavigationRailMenu(layout: presentation == .quick ? .quickPhone : .rail, slide: slide,
                           items: items, label: title, onDismiss: {
            slide.cancel()
            control.dismiss(.actions)
        }) { id in
            guard control.selected == .actions else { return }
            slide.cancel()
            control.dismiss(.actions)
            onSelect(id)
        }
    }
}

/// The same sections and targets serve anchored actions, rail menus and message menus.
enum ActionMenuSurface {
    enum Layout {
        case rail, message, sheet, quickPhone, quickRail
        var quick: Bool { self == .quickPhone || self == .quickRail }
        var inset: CGFloat { self == .message ? 5 : FlareSizes.spacing2xs }
        // Popover padding starts inside the one-point border.
        var contentInset: CGFloat { inset + (self == .sheet ? 0 : 1) }
        var radius: CGFloat { self == .message ? FlareSizes.radiusCard : FlareSizes.radiusXl }
        var separatorHeight: CGFloat {
            if quick { return 7 }
            return self == .rail ? 1 : 9
        }
        var separatorInset: CGFloat { quick ? FlareSizes.spacing2sm : self == .sheet ? FlareSizes.controlPadXMd : 0 }
        var rowHeight: CGFloat {
            switch self {
            case .rail: return 42
            case .quickPhone: return FlareSizes.touchTarget
            case .quickRail:
                #if os(iOS)
                return FlareSizes.touchTargetMin
                #else
                return 42
                #endif
            case .message: return 33
            case .sheet: return FlareSizes.componentListRowMinHeight
            }
        }
        func height(rows: Int, sections: Int) -> CGFloat {
            2 * contentInset + rowHeight * CGFloat(rows) + CGFloat(max(0, sections - 1)) * separatorHeight
        }
    }

    static func rows<Row: View>(_ sections: [[FlareActionItem]], colors: FlareColors, layout: Layout,
                                @ViewBuilder row: @escaping (FlareActionItem) -> Row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
                if index > 0 {
                    Rectangle().fill(colors.borderPrimary).frame(height: 1)
                        .padding(.horizontal, layout.separatorInset)
                        .padding(.vertical, (layout.separatorHeight - 1) / 2)
                }
                ForEach(section) { item in row(item) }
            }
        }
    }

    static func sheet<Row: View>(_ sections: [[FlareActionItem]], label: String, colors: FlareColors,
                                 layout: Layout = .rail, width: CGFloat? = nil, maxWidth: CGFloat = ActionMenuRules.maxWidth,
                                 @ViewBuilder row: @escaping (FlareActionItem) -> Row) -> some View {
        rows(sections, colors: colors, layout: layout, row: row)
            .padding(layout.contentInset)
            // Content width, clamped — the host's labels decide, within the kit's bounds.
            .frame(minWidth: width ?? min(ActionMenuRules.minWidth, maxWidth), maxWidth: width ?? maxWidth, alignment: .leading)
            .fixedSize(horizontal: width == nil, vertical: false)
            .background {
                // Quick menus frame the scroll viewport so the border stays put.
                if !layout.quick { surface(layout, colors) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    static func surface(_ layout: Layout, _ colors: FlareColors) -> some View {
        RoundedRectangle(cornerRadius: layout.radius)
            .fill(colors.bgPrimary)
            .overlay(RoundedRectangle(cornerRadius: layout.radius).strokeBorder(colors.borderPrimary, lineWidth: 1))
    }

    @ViewBuilder
    static func row(_ item: FlareActionItem, _ colors: FlareColors, layout: Layout = .rail,
                    submenu: Bool = false, highlighted: Bool = false,
                    fontSize: CGFloat? = nil,
                    onSelect: @escaping () -> Void) -> some View {
        let sheet = layout == .sheet
        let glyphSize = layout == .message ? FlareSizes.iconSizeSm : FlareSizes.iconSizeMd
        let tint = item.danger ? colors.errorText : !item.enabled ? colors.textDisabled
            : highlighted ? colors.primaryText : layout.quick ? colors.menuText : colors.textPrimary
        let iconTint = layout.quick ? colors.menuIcon : colors.textSecondary
        let size = fontSize ?? (sheet ? FlareTextRoles.listRowMobile.fontSize : FlareSizes.fontSizeLg)
        let button = Button(action: onSelect) {
            HStack(spacing: sheet ? 9 : layout == .message ? 10 : 12) {
                if let icon = ActionMenuRules.icon(item, sheet: sheet) {
                    Group {
                        if layout.quick, let outline = QuickMenuOutline(rawValue: icon) {
                            outline.fill().frame(width: glyphSize, height: glyphSize)
                        } else {
                            FlareIconImage(name: icon, size: glyphSize)
                        }
                    }
                        .foregroundColor(sheet || highlighted || item.danger || !item.enabled || item.pressed == true
                                         ? tint : iconTint)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                    Text(ActionMenuRules.title(item))
                        .font(.system(size: size))
                        .foregroundColor(tint)
                        .lineLimit(layout.quick ? nil : 1)
                        .fixedSize(horizontal: false, vertical: layout.quick)
                    if let secondLine = ActionMenuRules.secondLine(item) {
                        Text(secondLine).font(FlareTextRoles.caption.font).foregroundColor(colors.textSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if submenu || (sheet && item.pressed == true) {
                    IconView(submenu ? "chevron-right" : "check", size: FlareSizes.iconSizeSm,
                             color: colors.textSecondary)
                }
            }
            .padding(.horizontal, sheet ? 18 : layout == .rail || layout.quick ? 13 : FlareSizes.spacing2sm)
            .padding(.vertical, layout.quick ? 7 : 0)
            .frame(maxWidth: .infinity, minHeight: layout.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!item.enabled)
        .accessibilityAddTraits(ActionMenuRules.traits(item))
        if let name = item.accessibilityLabel { button.accessibilityLabel(name) } else { button }
    }
}

/// ``ActionMenuView``'s pure rules, shared by the view and its tests.
enum ActionMenuRules {
    /// The visible items in host order, split into sections: a new section starts before an item
    /// whose group is set and differs from the last group seen. Empty when nothing is visible.
    static func sections(_ items: [FlareActionItem]) -> [[FlareActionItem]] {
        var sections: [[FlareActionItem]] = []
        var lastGroup: String?
        for item in items where item.visible {
            if sections.isEmpty || (item.group != nil && item.group != lastGroup) {
                sections.append([item])
            } else {
                sections[sections.count - 1].append(item)
            }
            if let group = item.group { lastGroup = group }
        }
        return sections
    }

    /// The row's title: the label, then the badge as compact trailing text.
    static func title(_ item: FlareActionItem) -> String {
        guard let badge = item.badge, !badge.isEmpty else { return item.label }
        return "\(item.label)  \(badge)"
    }

    /// The row's second line: why a disabled item is disabled.
    static func secondLine(_ item: FlareActionItem) -> String? {
        guard !item.enabled, let reason = item.disabledReason, !reason.isEmpty else { return nil }
        return reason
    }

    /// On a sheet the check is trailing, so a selected option keeps its leading icon.
    static func icon(_ item: FlareActionItem, sheet: Bool = false) -> String? {
        if !sheet && item.pressed == true { return "check" }
        guard let icon = item.icon else { return nil }
        return flareIconNameOrFallback(flareActionIconAliases[icon] ?? icon)
    }

    /// A pressed item is selected for assistive technology; any other item adds nothing.
    static func traits(_ item: FlareActionItem) -> AccessibilityTraits {
        item.pressed == true ? .isSelected : []
    }

    /// The menu's width bounds. The same numbers on all four kits: the content decides the width,
    /// these only stop it being a sliver or a page.
    static let minWidth: CGFloat = 206
    static let maxWidth: CGFloat = 280
}

extension View {
    func quickMenuTrigger() -> some View {
        frame(width: FlareSizes.touchTarget, height: FlareSizes.touchTarget)
            .contentShape(Rectangle())
    }
}

/// The launcher's four outline variants follow the shared 24-unit icon grid.
/// All other menu items keep the registry's normal FlareIconImage.
enum QuickMenuOutline: String, Shape {
    case comment, personAdd = "person-add", people, scan

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        var path = Path()
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        switch self {
        case .comment:
            path.addArc(center: p(12, 12), radius: 10, startAngle: .degrees(154),
                        endAngle: .degrees(475), clockwise: false)
            path.addLine(to: p(3.2, 22))
            path.addQuadCurve(to: p(2, 20.8), control: p(1.7, 22.3))
            path.closeSubpath()
        case .personAdd, .people:
            path.addEllipse(in: CGRect(x: 5, y: 3, width: 8, height: 8))
            path.move(to: p(2, 21))
            path.addArc(tangent1End: p(2, 15), tangent2End: p(6, 15), radius: 4)
            path.addArc(tangent1End: p(16, 15), tangent2End: p(16, 21), radius: 4)
            path.addLine(to: p(16, 21))
            if self == .personAdd {
                path.move(to: p(16, 11))
                path.addLine(to: p(22, 11))
                path.move(to: p(19, 8))
                path.addLine(to: p(19, 14))
            } else {
                path.move(to: p(16, 3.13))
                path.addCurve(to: p(16, 10.87), control1: p(20, 4.15), control2: p(20, 9.85))
                path.move(to: p(19, 15.13))
                path.addQuadCurve(to: p(22, 19), control: p(22, 16))
                path.addLine(to: p(22, 21))
            }
        case .scan:
            for x: CGFloat in [3, 21] {
                for y: CGFloat in [3, 21] {
                    let end = p(x == 3 ? 7 : 17, y)
                    path.move(to: p(x, y == 3 ? 7 : 17))
                    path.addArc(tangent1End: p(x, y), tangent2End: end, radius: 2)
                    path.addLine(to: end)
                }
            }
            path.move(to: p(7, 12))
            path.addLine(to: p(17, 12))
        }
        let grid = CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale)
        return path.applying(grid).strokedPath(StrokeStyle(lineWidth: 1.85 * scale, lineCap: .round, lineJoin: .round))
    }
}
