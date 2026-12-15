import SwiftUI

/// Hold-to-talk voice button — a composable composer part. Press and hold to
/// record, release to send, slide up past the threshold to cancel. The host
/// owns the actual recording via the callbacks; all labels are host-provided.
public struct FlareVoiceHoldButton: View {
    private let label: String?
    private let recordingLabel: String?
    private let cancelLabel: String?
    private let cancelThreshold: CGFloat
    private let onStart: (() -> Void)?
    private let onEnd: (() -> Void)?
    private let onCancel: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @State private var pressing = false
    @State private var willCancel = false

    public init(label: String? = nil,
                recordingLabel: String? = nil,
                cancelLabel: String? = nil,
                cancelThreshold: CGFloat = 80,
                onStart: (() -> Void)? = nil, onEnd: (() -> Void)? = nil,
                onCancel: (() -> Void)? = nil) {
        self.label = label; self.recordingLabel = recordingLabel
        self.cancelLabel = cancelLabel; self.cancelThreshold = cancelThreshold
        self.onStart = onStart; self.onEnd = onEnd; self.onCancel = onCancel
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let bg = !pressing ? colors.bgSecondary : (willCancel ? colors.error : colors.primary)
        let fg = !pressing ? colors.textSecondary : Color.white
        Text(pressing ? (willCancel ? cancelLabel ?? strings.releaseToCancel : recordingLabel ?? strings.voiceHoldButtonRecording) : label ?? strings.voiceHoldButtonLabel)
            .font(.system(size: FlareSizes.fontSizeLg, weight: .medium))
            .foregroundColor(fg)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.componentComposerActionHeight)
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).fill(bg))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        if !pressing { pressing = true; willCancel = false; onStart?() }
                        let cancel = v.translation.height < -cancelThreshold
                        // Sliding past the line changes what letting go means, so it is felt as well as seen.
                        if flareHapticCrossed(was: willCancel, now: cancel) { flareHapticTick() }
                        if cancel != willCancel { willCancel = cancel }
                    }
                    .onEnded { _ in
                        let cancel = willCancel
                        pressing = false; willCancel = false
                        cancel ? onCancel?() : onEnd?()
                    }
            )
    }
}

/// Where a "+" panel tile comes from: a built-in feature the app's feature switches govern, or an entry an
/// authorized plugin declares (a `composer-action` contribution).
public enum FlareComposerActionKind: String, Sendable, Equatable {
    case feature
    case plugin
}

/// One attachment/action tile in ``FlareComposerActionPanel``.
public struct FlareComposerAction: Identifiable {
    public let id: String
    /// The host's label. Nil takes the kit's copy for a built-in id (``resolvedLabel(_:)``), so a host passing the
    /// built-in items through never writes their text.
    public let label: String?
    /// Semantic kit icon name (``flareIconNames``) on the tile. A name the registry does not know draws the generic
    /// `plugin` glyph (``resolvedIcon``).
    public let icon: String
    /// Built-in feature or plugin entry; nil for a host's own tile.
    public let kind: FlareComposerActionKind?
    public static let attachments = "attachments"
    public static let interactions = "interactions"
    public let group: String?
    public let order: Int?
    public let visible: Bool
    public private(set) var enabled: Bool
    public let badge: String?
    public let intent: String?
    public let accessibilityLabel: String?
    public private(set) var disabledReason: String?
    public init(
        id: String,
        label: String? = nil,
        icon: String,
        kind: FlareComposerActionKind? = nil,
        group: String? = nil,
        order: Int? = nil,
        visible: Bool = true,
        enabled: Bool = true,
        badge: String? = nil,
        intent: String? = nil,
        accessibilityLabel: String? = nil,
        disabledReason: String? = nil
    ) {
        self.id = id; self.label = label; self.icon = icon; self.kind = kind
        self.group = group; self.order = order; self.visible = visible; self.enabled = enabled
        self.badge = badge; self.intent = intent; self.accessibilityLabel = accessibilityLabel
        self.disabledReason = disabledReason
    }

    /// A temporary restriction keeps each tile's identity and any stronger host restriction.
    func blocked(_ reason: String) -> Self {
        var tile = self
        tile.enabled = false
        tile.disabledReason = disabledReason ?? reason
        return tile
    }

    /// The label the tile shows: the host's, else the kit's copy for a built-in id, else the id itself so a tile
    /// never renders blank.
    public func resolvedLabel(_ strings: FlareStrings) -> String {
        if let label { return label }
        return Self.kitLabel(id, strings) ?? id
    }

    /// The kit's copy for the ids the panel knows, the eight built-in items first (`composerActions`).
    static func kitLabel(_ id: String, _ strings: FlareStrings) -> String? {
        switch id {
        case "image": return strings.actionImage
        case "camera": return strings.actionCamera
        case "video": return strings.actionVideo
        case "file": return strings.actionFile
        case "voice": return strings.composerVoice
        case "location": return strings.actionLocation
        case "card", "contact": return strings.actionCard
        case "poll", "vote": return strings.actionVote
        case "task": return strings.actionTask
        case "schedule", "event": return strings.actionSchedule
        default: return nil
        }
    }

    /// The icon the tile draws: its own name, or for a name not in the registry (a plugin's old manifest, a name
    /// from a newer kit or menu) the generic `plugin` glyph — a tile never draws the unknown-name question mark.
    public var resolvedIcon: String {
        flareIconNameOrFallback(icon) ?? "plugin"
    }
}

/// Business availability supplied by the host. Host-owned presentation, not an authorization decision: the
/// server still decides what may be sent.
public struct FlareComposerCapabilities: Sendable, Equatable {
    /// Controls the message composer can present before the optional menu arrives.
    public static let standardToolIDs: Set<String> = ["emoji", "voice", "image", "richText", "attachments"]

    /// The "+" panel ids to keep; nil keeps every tile.
    public let availableActionIDs: Set<String>?
    /// The toolbar keys to offer: `emoji`, `mention`, `voice`, `image`, `richText` and `attachments` (the "+" key).
    /// Nil offers every key.
    public let availableToolIDs: Set<String>?
    public init(availableActionIDs: Set<String>? = nil, availableToolIDs: Set<String>? = nil) {
        self.availableActionIDs = availableActionIDs
        self.availableToolIDs = availableToolIDs
    }

    /// Whether the toolbar offers the key `id`.
    public func allowsTool(_ id: String) -> Bool { availableToolIDs?.contains(id) ?? true }
}

/// Defaults -> capabilities -> host list. A host list is a full replacement.
public func resolveComposerActions(
    defaults: [FlareComposerAction],
    capabilities: FlareComposerCapabilities = FlareComposerCapabilities(),
    actions: [FlareComposerAction]? = nil
) -> [FlareComposerAction] {
    var seen = Set<String>()
    return (actions ?? defaults).enumerated()
        .filter { _, action in
            action.visible && !action.id.isEmpty && seen.insert(action.id).inserted &&
                (capabilities.availableActionIDs?.contains(action.id) ?? true)
        }
        .sorted { left, right in
            let leftOrder = left.element.order ?? left.offset
            let rightOrder = right.element.order ?? right.offset
            return leftOrder == rightOrder ? left.offset < right.offset : leftOrder < rightOrder
        }
        .map(\.element)
}

/// How ``FlareComposerActionPanel`` lays out: a phone pages the grid sideways, a desktop shows at most `rows` rows and
/// scrolls the rest.
public enum FlareComposerPanelFormFactor: Sendable {
    case mobile, desktop
}

/// The pages of a "+" grid on a phone: `rows` × `columns` tiles each, in order.
func composerPanelPages<T>(_ items: [T], rows: Int, columns: Int) -> [[T]] {
    let size = max(1, rows * columns)
    return stride(from: 0, to: items.count, by: size).map { Array(items[$0..<min($0 + size, items.count)]) }
}

/// The page a reader stays on when the list changes: the same one, clamped when pages go away.
func composerPanelPage(_ current: Int, pages: Int) -> Int { min(max(0, current), max(0, pages - 1)) }

/// The composer's grid of attachment actions. Arrows move between available
/// buttons and Return performs the focused action. Its host handles Escape.
///
/// Items are ordered by `order`, then by position. On a phone (`formFactor` `.mobile`) the grid pages sideways,
/// `rows` × `columns` per page, with page dots; on a desktop it shows at most `rows` rows and scrolls. A new list keeps
/// the page the reader is on (clamped when pages go away); a tile that appears fades in (150 ms, none with reduced
/// motion).
public struct FlareComposerActionPanel: View {
    private let actions: [FlareComposerAction]?
    private let capabilities: FlareComposerCapabilities
    private let columns: Int
    private let formFactor: FlareComposerPanelFormFactor
    @Environment(\.flareControlMetrics) private var controls
    private let rows: Int?
    private let loading: Bool
    private let onAction: ((FlareComposerAction) -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var group = "all"
    @State private var highlighted: String?
    @FocusState private var focused: String?
    @GestureState private var drag: CGFloat = 0

    /// Height of one row of tiles.
    public static let rowHeight: CGFloat = 81

    /// `rows`: rows per page on a phone (default 2), most rows shown on a desktop (default 3).
    /// `loading`: plugin items are still on their way — skeleton tiles stand in after the others, so the panel opens
    /// at once (docs/plugin-experience.md §4.1).
    public init(actions: [FlareComposerAction]? = nil,
                capabilities: FlareComposerCapabilities = FlareComposerCapabilities(),
                columns: Int = 4,
                formFactor: FlareComposerPanelFormFactor = .mobile,
                rows: Int? = nil,
                loading: Bool = false,
                onAction: ((FlareComposerAction) -> Void)? = nil) {
        self.actions = actions; self.capabilities = capabilities
        self.columns = max(1, columns); self.formFactor = formFactor
        self.rows = rows; self.loading = loading; self.onAction = onAction
    }

    /// The skeleton tiles drawn while plugin items load: the rest of the last row, or one row when it is full.
    static func loadingSlots(after count: Int, columns: Int) -> Int { columns - count % max(1, columns) }

    private static let loadingIDPrefix = "flare.composer.loading."

    /// The built-in feature ids in panel order, the same on every platform (`composerActions.defaults`). Polls come
    /// from a plugin, not the built-in set.
    public static let defaultActionIDs = ["image", "camera", "video", "file", "voice", "location", "card"]

    /// Attachment tiles built from host-overridable copy. Pass a different
    /// ``FlareStrings`` (or the environment value) to relabel them.
    public static func actions(for strings: FlareStrings) -> [FlareComposerAction] {
        [
            .init(id: "image", label: strings.actionImage, icon: "image", kind: .feature),
            .init(id: "camera", label: strings.actionCamera, icon: "camera", kind: .feature),
            .init(id: "video", label: strings.actionVideo, icon: "video", kind: .feature),
            .init(id: "file", label: strings.actionFile, icon: "file", kind: .feature),
            .init(id: "voice", label: strings.composerVoice, icon: "mic", kind: .feature),
            .init(id: "location", label: strings.actionLocation, icon: "location", kind: .feature),
            .init(id: "card", label: strings.actionCard, icon: "card", kind: .feature),
        ]
    }

    /// Default tiles with the kit's built-in copy. Prefer leaving `actions` unset so the
    /// view resolves them from the environment instead.
    public static let defaultActions: [FlareComposerAction] = actions(for: FlareStrings())

    private var paged: Bool { formFactor == .mobile }
    private static let desktopRows = 3
    var rowCount: Int { max(1, rows ?? (paged ? 2 : Self.desktopRows)) }
    private var gridHeight: CGFloat { Self.gridHeight(rows: rowCount) }

    private static func gridHeight(rows: Int) -> CGFloat {
        CGFloat(rows) * rowHeight + CGFloat(rows - 1) * FlareSizes.spacing2sm
    }

    /// Preferred height of the anchored desktop panel, including both insets.
    static var defaultDesktopHeight: CGFloat {
        gridHeight(rows: desktopRows) + 2 * FlareSizes.spacing2sm + FlareSizes.spacingXl + FlareSizes.spacingSm
    }

    static func showsFilters(_ actions: [FlareComposerAction]) -> Bool {
        actions.contains { $0.group == FlareComposerAction.attachments } &&
            actions.contains { $0.group == FlareComposerAction.interactions }
    }

    static func filtered(_ actions: [FlareComposerAction], group: String) -> [FlareComposerAction] {
        guard group != "all", showsFilters(actions) else { return actions }
        return actions.filter { $0.group == group }
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let resolved = resolveComposerActions(
            defaults: Self.actions(for: strings),
            capabilities: capabilities,
            actions: self.actions
        )
        let filters = Self.showsFilters(resolved)
        let actions = Self.filtered(resolved, group: group) + (loading && (!filters || group == "all") ? (0..<Self.loadingSlots(after: resolved.count, columns: columns)).map {
            FlareComposerAction(id: Self.loadingIDPrefix + String($0), icon: "", enabled: false)
        } : [])
        let keyboard = ComposerPanelKeyboard(actions: actions, columns: columns, rowsPerPage: paged ? rowCount : nil)
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            if !controls.phone {
                Text(strings.composerToolsTitle)
                    .font(.system(size: FlareTextRoles.section.fontSize, weight: .medium))
                    .foregroundColor(colors.textSecondary)
                    .frame(height: FlareSizes.spacingXl)
                    .padding(.horizontal, FlareSizes.spacing2xs)
                    .accessibilityHidden(true)
            }
            if filters {
                FilterTabsView(options: [
                    .init(value: "all", label: strings.composerFilterAll),
                    .init(value: FlareComposerAction.attachments, label: strings.composerFilterAttachments),
                    .init(value: FlareComposerAction.interactions, label: strings.composerFilterInteractions),
                ], selection: $group)
            }
            if paged {
                mobileGrid(actions, colors)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: true) { grid(actions, colors) }
                        .frame(maxHeight: gridHeight)
                        .onChange(of: highlighted) { id in
                            if let id { proxy.scrollTo(id) }
                        }
                        .onChange(of: keyboard) { menu in
                            if let id = menu.current(on: page, keeping: highlighted) { proxy.scrollTo(id) }
                        }
                }
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: FlareMotion.fast), value: actions.map(\.id))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(strings.composerToolsTitle)
        .accessibilityAddTraits(.isHeader)
        .padding(FlareSizes.spacing2sm)
        .frame(maxWidth: .infinity)
        .background(colors.bgPrimary)
        // Rebind hardware shortcuts when availability changes while the panel remains open.
        .background { if onAction != nil { shortcuts(keyboard, actions).id(keyboard) } }
        .onChange(of: filters) { enabled in
            if !enabled { group = "all"; page = 0; highlighted = nil }
        }
        .onChange(of: actions.map(\.id)) { _ in
            if filters { page = 0; highlighted = nil; restoreFocus(keyboard) }
        }
        .onAppear { restoreFocus(keyboard) }
        .onChange(of: keyboard) { restoreFocus($0) }
        .onChange(of: page) { _ in restoreFocus(keyboard) }
        .onChange(of: focused) { id in
            if paged, id == nil { highlighted = nil }
            if let id, keyboard.current(on: page, keeping: id) == id { highlighted = id }
        }
    }

    private func mobileGrid(_ actions: [FlareComposerAction], _ colors: FlareColors) -> some View {
        let pages = composerPanelPages(actions, rows: rowCount, columns: columns)
        let current = composerPanelPage(page, pages: pages.count)
        return VStack(spacing: FlareSizes.spacingSm) {
            GeometryReader { geometry in
                let width = geometry.size.width
                HStack(alignment: .top, spacing: 0) {
                    ForEach(pages.indices, id: \.self) { index in
                        grid(pages[index], colors)
                            .frame(width: width, height: gridHeight, alignment: .top)
                            // Another page is off screen: VoiceOver pages with a scroll instead.
                            .disabled(index != current)
                            .accessibilityHidden(index != current)
                    }
                }
                .offset(x: -CGFloat(current) * width + drag)
                .animation(reduceMotion ? nil : .easeOut(duration: FlareMotion.fast), value: current)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 10)
                        .updating($drag) { value, state, _ in state = value.translation.width }
                        .onEnded { value in
                            let threshold = width / 4
                            if value.translation.width < -threshold { page = min(current + 1, pages.count - 1) }
                            if value.translation.width > threshold { page = max(current - 1, 0) }
                        }
                )
            }
            .frame(height: gridHeight)
            .clipped()
            .accessibilityElement(children: .contain)
            .accessibilityScrollAction { edge in
                switch edge {
                case .trailing: page = min(current + 1, pages.count - 1)
                case .leading: page = max(current - 1, 0)
                default: break
                }
            }
            if pages.count > 1 {
                // The pager carries paging for VoiceOver; the dots only show where the reader is.
                HStack(spacing: FlareSizes.spacingXs) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == current ? colors.primary : colors.borderPrimary)
                            .frame(width: index == current ? 12 : 5, height: 5)
                    }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: FlareMotion.fast), value: current)
                .accessibilityHidden(true)
            }
        }
    }

    private func restoreFocus(_ keyboard: ComposerPanelKeyboard) {
        page = keyboard.clampedPage(page)
        // Opening and swiping on a phone are not keyboard navigation.
        guard onAction != nil, !paged || highlighted != nil else { return }
        highlighted = keyboard.current(on: page, keeping: highlighted)
        focused = highlighted
    }

    /// Hardware commands are scoped to the mounted panel, including on iOS 16.
    /// Escape belongs to the surrounding layer, which also restores the trigger.
    private func shortcuts(_ keyboard: ComposerPanelKeyboard, _ actions: [FlareComposerAction]) -> some View {
        ForEach(ComposerPanelKeyboard.Key.allCases, id: \.self) { key in
            Button {
                switch keyboard.command(key, active: highlighted, page: page) {
                case .focus(let id, let destination):
                    highlighted = id
                    if destination == page { focused = id }
                    else { page = destination }
                case .select(let id):
                    if let action = actions.first(where: { $0.id == id && $0.enabled }) { onAction?(action) }
                case nil: break
                }
            } label: { EmptyView() }
            .keyboardShortcut(key.equivalent, modifiers: [])
            .frame(width: .zero, height: .zero)
            .accessibilityHidden(true)
        }
    }

    private func grid(_ items: [FlareComposerAction], _ colors: FlareColors) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: FlareSizes.spacingXs), count: columns),
                  spacing: FlareSizes.spacing2sm) {
            ForEach(items) { action in
                if action.id.hasPrefix(Self.loadingIDPrefix) {
                    loadingTile
                } else {
                    tile(action, colors)
                }
            }
        }
    }

    /// A plugin item still loading: the kit skeleton of a tile (still under Reduce Motion).
    private var loadingTile: some View {
        SkeletonView(variant: .tile, still: reduceMotion)
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight)
            .accessibilityHidden(true)
            .transition(.opacity)
    }

    private func tile(_ action: FlareComposerAction, _ colors: FlareColors) -> some View {
        let label = action.resolvedLabel(strings)
        return Button { onAction?(action) } label: {
            VStack(spacing: 5) {
                FlareIconTile(action.resolvedIcon, size: .action)
                Text(label).font(.system(size: FlareTextRoles.section.fontSize, weight: .medium))
                    .foregroundColor(colors.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(action.accessibilityLabel ?? label)
        .accessibilityHint(action.enabled ? "" : (action.disabledReason ?? ""))
        .flareComposerFocus($focused, equals: action.id) {
            if action.enabled { onAction?(action) }
        }
        .disabled(!action.enabled)
        .background {
            if (paged ? focused : highlighted) == action.id && action.enabled {
                RoundedRectangle(cornerRadius: FlareSizes.radiusMd).fill(colors.bgSelected)
            }
        }
        .opacity(action.enabled ? 1 : FlareOpacity.disabled)
        .id(action.id)
        .transition(.opacity)
    }
}

/// Send button (发送) — a composable composer part. Theme primary when active,
/// disabled otherwise; fires onSend only when active.
///
/// The paper plane keeps its touch target while the disabled state fades the glyph.
public struct FlareComposerSendButton: View {
    /// Shared with `ComposerView` so the two send keys can't drift.
    static let side = FlareSizes.componentComposerActionWidth
    @Environment(\.flareControlMetrics) private var controls

    private let active: Bool
    private let label: String?
    private let onSend: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    /// `label` names the key for assistive technology (default ``FlareStrings/send``; 保存编辑 while editing).
    public init(active: Bool, label: String? = nil, onSend: (() -> Void)? = nil) {
        self.active = active
        self.label = label
        self.onSend = onSend
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        Button { if active { onSend?() } } label: {
            FlareIconImage(name: "send", size: controls.glyph)
                .frame(width: Self.side, height: Self.side)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundColor(colors.primaryText.opacity(active ? 1 : FlareOpacity.sendDisabled))
        .disabled(!active)
        .accessibilityLabel(Text(label ?? strings.send))
    }
}

/// Reply strip (回复条) — a composable composer part shown above the input when
/// replying. Left brand rail + sender / summary + cancel.
public struct FlareComposerReplyStrip: View {
    private let senderName: String
    private let summary: String
    private let label: String?
    private let onCancel: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(senderName: String, summary: String, label: String? = nil,
                onCancel: (() -> Void)? = nil) {
        self.senderName = senderName
        self.summary = summary
        self.label = label
        self.onCancel = onCancel
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(label ?? strings.composerReply) \(senderName)")
                    .font(.system(size: FlareSizes.fontSizeXs, weight: .semibold))
                    .foregroundColor(colors.primaryText)
                Text(summary)
                    .font(.system(size: FlareSizes.fontSizeSm))
                    .foregroundColor(colors.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button { onCancel?() } label: {
                Image(systemName: flareIconSymbol("close")).font(.system(size: 18)).foregroundColor(colors.textTertiary)
                    .flareTouchTarget()
            }
            .buttonStyle(.plain)
            .flareCompactLayout(width: 18, height: 18)
            .accessibilityLabel(strings.cancelReply)
        }
        .padding(.horizontal, FlareSizes.spacingSm).padding(.vertical, FlareSizes.spacingXs)
        .background(
            RoundedRectangle(cornerRadius: FlareSizes.radiusMd).fill(colors.messageReplyBackground)
        )
        .overlay(
            HStack { Rectangle().fill(colors.messageReplyBorder).frame(width: 3); Spacer() }
                .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusMd))
        )
    }
}
