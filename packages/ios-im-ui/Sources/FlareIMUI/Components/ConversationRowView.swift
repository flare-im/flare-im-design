import SwiftUI

/// Canonical row: identity and preview flex; timestamp and unread never compete with them.
public struct ConversationRowView: View {
    private let item: ConversationRowData
    private let active: Bool
    private let avatarSize: CGFloat
    private let draftLabel: String?
    private let mentionLabel: String?
    private let compact: Bool
    private let onSelect: ((ConversationRowData) -> Void)?
    private let onLongPress: ((ConversationRowData) -> Void)?
    private let capabilities: FlareConversationActionCapabilities
    private let onAction: ((ConversationRowData, FlareConversationAction) -> Void)?
    @ScaledMetric(relativeTo: .headline) private var titleSize = FlareTextRoles.listRow.fontSize
    /// The phone row's title is a step larger (Vue `.im-conv-item--mobile .im-conv-item__title`).
    @ScaledMetric(relativeTo: .headline) private var mobileTitleSize = FlareTextRoles.listRowMobile.fontSize
    @ScaledMetric(relativeTo: .body) private var previewSize = FlareSizes.fontSizeMd
    @ScaledMetric(relativeTo: .body) private var mobilePreviewSize = FlareSizes.fontSizeLg
    @ScaledMetric(relativeTo: .caption) private var timestampSize = FlareTextRoles.caption.fontSize
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings
    @FocusState private var focused: Bool
    @State private var hovered = false
    @State private var pointerAnchor: CGPoint = .zero
    @State private var pointerMenu: AnchoredMenuTarget?

    public init(item: ConversationRowData, active: Bool = false, avatarSize: CGFloat = FlareSizes.componentConversationAvatarMobileSize,
                draftLabel: String? = nil, mentionLabel: String? = nil,
                onSelect: ((ConversationRowData) -> Void)? = nil,
                onLongPress: ((ConversationRowData) -> Void)? = nil, compact: Bool? = nil,
                capabilities: FlareConversationActionCapabilities = .init(),
                onAction: ((ConversationRowData, FlareConversationAction) -> Void)? = nil) {
        self.item = item; self.active = active; self.avatarSize = avatarSize
        self.draftLabel = draftLabel; self.mentionLabel = mentionLabel
        self.onSelect = onSelect; self.onLongPress = onLongPress
        self.capabilities = capabilities; self.onAction = onAction
        #if os(macOS)
        self.compact = compact ?? true
        #else
        self.compact = compact ?? false
        #endif
    }

    private var colors: FlareColors { FlareColors.of(scheme, brand: brand) }
    private var largeText: Bool { typeSize.isAccessibilitySize }
    private var mention: String {
        (mentionLabel ?? strings.conversationRowMention)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
    }
    private var prefix: String {
        switch item.previewKind {
        case "failed": return "[\(strings.messageFailed)] "
        case "draft": return draftLabel ?? strings.conversationRowDraft
        case "mention": return mentionLabel ?? strings.conversationRowMention
        default: return ""
        }
    }
    private var preview: String {
        switch item.previewKind {
        case "draft": return (item.draftPreview ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        case "typing": return strings.typing
        default: return item.preview
        }
    }
    private var label: String {
        [item.title, item.hasUnread ? strings.unreadTab(item.unreadCount) : "",
         item.mentioned && item.previewKind != "mention" ? mention : "",
         item.pinned ? strings.conversationActionSheetPin : "", item.muted ? strings.muted : "",
         prefix + preview, item.timestampLabel].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    public var body: some View {
        Group {
            if let onSelect {
                selectableRow(onSelect)
            } else if let onLongPress {
                rowBody.onLongPressGesture(minimumDuration: 0.5) { onLongPress(item) }
            } else {
                rowBody
            }
        }
        .overlay(alignment: .topTrailing) {
            if compact, onAction != nil { pointerActions }
        }
        .onHover { hovered = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityAddTraits(onSelect == nil ? [] : .isButton)
        .accessibilityAction { onSelect?(item) }
        .accessibilityActions {
            if let onLongPress { Button(strings.more) { onLongPress(item) } }
        }
    }

    var menuItems: [FlareActionItem] {
        guard compact, onAction != nil else { return [] }
        let snapshot = FlareConversationActionSnapshot(id: item.id, title: item.title, pinned: item.pinned,
                                                       muted: item.muted, unreadCount: item.unreadCount)
        return ConversationActionSheetView(conversation: snapshot, capabilities: capabilities)
            .menuItems(strings: strings)
    }

    func chooseAction(_ id: String) {
        guard let action = FlareConversationAction(rawValue: id), menuItems.contains(where: { $0.id == id && $0.enabled })
        else { return }
        onAction?(item, action)
    }

    @ViewBuilder private var pointerActions: some View {
        let entries = menuItems
        if !entries.isEmpty {
            let control = AnchoredMenuControl(selected: $pointerMenu) { _ in
                DispatchQueue.main.async { focused = true }
            }
            let menu = ActionMenuView(items: entries, accessibilityLabel: item.title,
                                      presentation: .anchored, onSelect: chooseAction) {
                FlareHeaderIconLabel(menuIcon: "more")
                    .background(RoundedRectangle(cornerRadius: FlareSizes.radiusMd).fill(colors.bgPrimary))
            }
            ZStack(alignment: .topTrailing) {
                MessageSecondaryClick { point in
                    pointerAnchor = point
                    control.open(.actions)
                }
                if pointerMenu == .actions {
                    Color.clear.frame(width: 1, height: 1)
                        .modifier(AnchoredMenuTrigger(menu: .actions(menu.panel(control))))
                        .position(pointerAnchor)
                }
                // Keep the trigger mounted as the pointer moves off the row into the menu.
                menu
                    .padding(.top, FlareSizes.spacing3xs)
                    .padding(.trailing, FlareSizes.spacing2xs)
                    .opacity(hovered || focused ? 1 : 0)
                    .allowsHitTesting(hovered || focused)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }

    @ViewBuilder private func selectableRow(_ select: @escaping (ConversationRowData) -> Void) -> some View {
        let button = Button { select(item) } label: { rowBody }
            .buttonStyle(.plain).focused($focused)
        if let onLongPress {
            // A successful hold supersedes the button's pointer selection. The button owns keyboard activation.
            button.highPriorityGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in onLongPress(item) })
        } else {
            button
        }
    }

    private var rowBody: some View {
        let nameSize = compact ? titleSize : mobileTitleSize
        let summarySize = compact ? previewSize : mobilePreviewSize
        let leading = (compact ? FlareTextRoles.listRow : FlareTextRoles.listRowMobile).lineHeight
        return HStack(spacing: compact ? 11 : 13) {
            AvatarView(userId: item.id, displayName: item.title, avatarURL: item.avatarURL, localPath: item.avatarLocalPath,
                       size: compact ? FlareSizes.avatarSize : avatarSize, presence: item.presence, group: item.kind == .group)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 3) {
                    Text.flareTitle(item.title).font(.system(size: nameSize, weight: compact && active ? .bold : .semibold))
                        .tracking(nameSize * 0.008)
                        .foregroundColor(colors.textPrimary).lineLimit(largeText ? 2 : 1)
                    if item.muted || item.pinned {
                        IconView(item.muted ? "mute" : "pin", size: 13).fixedSize()
                    }
                }
                .frame(minHeight: nameSize * leading)
                (Text(prefix).foregroundColor(colors.errorText) + Text(preview).foregroundColor(colors.textSecondary))
                    .font(.system(size: summarySize)).lineLimit(largeText ? 2 : 1)
                    .frame(minHeight: summarySize * leading)
                if largeText && (!item.timestampLabel.isEmpty || item.hasUnread) { metadata }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if !largeText {
                metadata
                    .frame(maxWidth: FlareSizes.componentConversationRowMetaWidth, alignment: .trailing)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, compact ? FlareSizes.spacing2md : FlareSizes.componentConversationRowMobilePaddingX)
        .padding(.vertical, compact ? FlareSizes.spacing2sm : FlareSizes.componentConversationRowMobilePaddingY)
        .frame(minHeight: compact ? FlareSizes.conversationRowDesktopHeight : FlareSizes.conversationRowMobileHeight)
        .background(active ? colors.bgSelected : hovered ? colors.bgHover : item.pinned ? colors.bgSecondary : colors.bgPrimary)
        .overlay(alignment: .leading) {
            if compact && active {
                UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3)
                    .fill(colors.primary).frame(width: 3, height: 28)
            }
        }
        .overlay(Rectangle().strokeBorder(focused ? colors.borderSelected : .clear, lineWidth: 2))
        .contentShape(Rectangle())
    }

    private var metadata: some View {
        VStack(alignment: largeText ? .leading : .trailing, spacing: 6) {
            if !largeText || !item.timestampLabel.isEmpty {
                Text(item.timestampLabel).font(.system(size: timestampSize))
                    .foregroundColor(colors.textSecondary)
                    .monospacedDigit().lineLimit(largeText ? 2 : 1)
                    .frame(minHeight: 18)
            }
            if item.hasUnread {
                Text(item.unreadLabel).font(.system(size: FlareSizes.fontSizeXs, weight: .semibold)).monospacedDigit()
                    .foregroundColor(item.muted ? colors.textSecondary : .white)
                    .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
                    .background(Capsule().fill(item.muted ? colors.borderSecondary : colors.error))
            } else if !largeText {
                Color.clear.frame(width: 1, height: 18)
            }
        }
    }
}
