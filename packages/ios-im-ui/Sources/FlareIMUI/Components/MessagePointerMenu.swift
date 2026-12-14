import SwiftUI

/// Both the toolbar and the popup consult the same current snapshot as the sheet.
/// Missing permissions never leave an old command enabled under the cursor.
struct MessagePointerActions: Equatable {
    static let reactionsID = "messageActionReactions"
    let sections: [[FlareActionItem]]
    let loading: Bool
    var items: [FlareActionItem] { sections.flatMap { $0 } }
    var canReact: Bool { items.contains { $0.id == Self.reactionsID && $0.enabled } }
    var canReply: Bool { items.contains { $0.id == "reply" && $0.enabled } }

    init(source: FlareMessageMenuSource, message: FlareMessageData, strings: FlareStrings, handlesReactions: Bool) {
        guard let snapshot = source.availability(message) else {
            loading = true
            sections = [[FlareActionItem(id: "loading", label: strings.messageMenuLoading, enabled: false)]]
            return
        }
        loading = false
        let groups = MessageMenuSections(source.entries(for: message, snapshot: snapshot, strings: strings))
        func row(_ entry: FlareMessageMenuEntry, danger: Bool = false) -> FlareActionItem {
            FlareActionItem(id: entry.id, label: entry.label, icon: entry.icon, enabled: entry.enabled, danger: danger)
        }
        var first = groups.quick.map { row($0) }
        if snapshot.canReact && handlesReactions {
            first.append(FlareActionItem(id: Self.reactionsID, label: strings.messageActionReactions, icon: "reaction"))
        }
        let available = [first, groups.list.map { row($0) }, groups.danger.map { row($0, danger: true) }]
            .filter { !$0.isEmpty }
        sections = available.isEmpty
            ? [[FlareActionItem(id: "empty", label: strings.messageActionSheetEmpty, enabled: false)]]
            : available
    }
}

/// Rows actually mounted in the open menu, in reading order. AppKit does not
/// build a SwiftUI accessibility tree on every XCTest host.
struct MessageMenuItemsKey: PreferenceKey {
    static let defaultValue: [FlareActionItem] = []
    static func reduce(value: inout [FlareActionItem], nextValue: () -> [FlareActionItem]) {
        value.append(contentsOf: nextValue())
    }
}

struct MessagePointerMenu: View {
    let actions: MessagePointerActions
    let selectedReactions: Set<String>
    let onAction: (String) -> Void
    let onReact: (String) -> Void
    let dismiss: () -> Void
    let width: CGFloat
    let height: CGFloat
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings
    @FocusState private var focused: String?
    @State private var highlighted: String?
    @Binding var choosingReaction: Bool

    private var picker: Bool { choosingReaction && actions.canReact }

    private var commands: [FlareActionItem] {
        picker ? flareQuickReactions.map { FlareActionItem(id: $0, label: $0) } : actions.items
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        Group {
            if picker {
                reactionPicker(colors)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        ActionMenuSurface.sheet(actions.sections, label: strings.messageActionSheetLabel,
                                                colors: colors, layout: .message, width: width) { item in
                            command(item, colors)
                        }
                    }
                    .onChange(of: highlighted) { id in
                        if let id { proxy.scrollTo(id) }
                    }
                }
                .frame(width: width, height: height)
            }
        }
        .background {
            ForEach(NavigationRailMenuKey.allCases, id: \.self) { key in
                Button { handle(key) } label: { EmptyView() }
                    .keyboardShortcut(key.equivalent, modifiers: [])
                    .frame(width: .zero, height: .zero)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { handle(.escape) }
        .onAppear { handle(.home) }
        .onChange(of: focused) { if let id = $0 { highlighted = id } }
        .onChange(of: actions) { next in
            if !next.canReact { choosingReaction = false }
            if !commands.contains(where: { $0.enabled && $0.id == highlighted }) { handle(.home) }
        }
    }

    private func command(_ item: FlareActionItem, _ colors: FlareColors) -> some View {
        ActionMenuSurface.row(item, colors, layout: .message, submenu: item.id == MessagePointerActions.reactionsID,
                              highlighted: highlighted == item.id) {
            select(item.id)
        }
        .preference(key: MessageMenuItemsKey.self, value: [item])
        .id(item.id)
        .accessibilityIdentifier("flare.message.menu.\(item.id)")
        .focused($focused, equals: item.id)
        .background {
            if item.enabled && item.id == highlighted {
                RoundedRectangle(cornerRadius: FlareSizes.radiusMd).fill(colors.bgSelected)
            }
        }
        .onHover { if $0 && item.enabled { focus(item.id) } }
    }

    private func reactionPicker(_ colors: FlareColors) -> some View {
        let column = GridItem(.flexible(minimum: FlareSizes.touchTargetMin), spacing: .zero)
        return LazyVGrid(columns: Array(repeating: column, count: 3), spacing: .zero) {
            ForEach(flareQuickReactions, id: \.self) { emoji in
                let selected = selectedReactions.contains(emoji)
                Button { select(emoji) } label: {
                    Text(emoji).font(.system(size: FlareSizes.componentMessageReactionSize))
                        .frame(minWidth: FlareSizes.touchTargetMin, minHeight: FlareSizes.componentMessageReactionHitHeight)
                        .background {
                            if highlighted == emoji { Circle().fill(colors.bgSelected) }
                        }
                        .overlay { if selected { Circle().strokeBorder(colors.borderSelected) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .focused($focused, equals: emoji)
                .onHover { if $0 { focus(emoji) } }
            }
        }
        .accessibilityLabel(strings.messageActionReactions)
        .accessibilityIdentifier("flare.message.menu.picker")
    }

    private func focus(_ id: String) {
        highlighted = id
        focused = id
    }

    func handle(_ key: NavigationRailMenuKey) {
        switch key.resolve(items: commands, active: highlighted) {
        case .focus(let id): focus(id)
        case .select(let id): select(id)
        case .dismiss:
            if picker {
                choosingReaction = false
                focus(MessagePointerActions.reactionsID)
            } else {
                dismiss()
            }
        case nil: break
        }
    }

    private func select(_ id: String) {
        guard commands.contains(where: { $0.enabled && $0.id == id }) else { return }
        if picker {
            onReact(id)
        } else if id == MessagePointerActions.reactionsID {
            choosingReaction = true
            if let first = flareQuickReactions.first { focus(first) }
        } else {
            onAction(id)
        }
    }
}
