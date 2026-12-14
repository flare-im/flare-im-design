import SwiftUI

/// The actions and reactions in one message's long-press panel. The host supplies
/// the snapshot and any additional entries, and performs the chosen action by id.
/// MessageListView hosts the panel over the conversation.
public struct MessageActionSheetView: View {
    private let availability: FlareMessageActionAvailability
    private let content: FlareMessageContent?
    private let hiddenActions: Set<String>
    private let actions: [FlareMessageMenuEntry]
    private let mediaSaved: Bool
    private let reactions: [String]
    private let selectedReactions: Set<String>
    private let label: String?
    private let emptyText: String?
    private let onAction: ((String) -> Void)?
    private let onReact: ((String) -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var quickLabelSize = FlareSizes.fontSizeMd
    @ScaledMetric(relativeTo: .body) private var rowLabelSize = FlareSizes.fontSize2xl

    public init(availability: FlareMessageActionAvailability = .init(),
                content: FlareMessageContent? = nil, hiddenActions: Set<String> = [],
                actions: [FlareMessageMenuEntry] = [], reactions: [String]? = nil,
                selectedReactions: Set<String> = [],
                label: String? = nil, emptyText: String? = nil, mediaSaved: Bool = false,
                onAction: ((String) -> Void)? = nil, onReact: ((String) -> Void)? = nil) {
        self.availability = availability
        self.content = content
        self.hiddenActions = hiddenActions
        self.actions = actions
        self.mediaSaved = mediaSaved
        self.reactions = availability.canReact && onReact != nil ? (reactions ?? flareQuickReactions) : []
        self.selectedReactions = selectedReactions
        self.label = label
        self.emptyText = emptyText
        self.onAction = onAction
        self.onReact = onReact
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let entries = messageMenuEntries(availability, strings: strings, hidden: hiddenActions, extra: actions,
                                         content: content, mediaSaved: mediaSaved)
        let sections = MessageMenuSections(entries)
        let hasHeader = !reactions.isEmpty || !sections.quick.isEmpty
        VStack(spacing: .zero) {
            if !reactions.isEmpty, let onReact {
                MessageReactionStrip(reactions: reactions, selectedReactions: selectedReactions,
                                     onReact: onReact, presentation: .sheet)
                    .padding(.bottom, 7)
            }
            if !sections.quick.isEmpty { quickGrid(sections.quick, colors) }
            if !sections.list.isEmpty {
                if hasHeader { separator(colors) }
                rows(sections.list, colors, danger: false)
            }
            if !sections.danger.isEmpty {
                if hasHeader || !sections.list.isEmpty { separator(colors) }
                rows(sections.danger, colors, danger: true)
            }
            if entries.isEmpty && reactions.isEmpty {
                Text(emptyText ?? strings.messageActionSheetEmpty)
                    .font(.system(size: rowLabelSize))
                    .foregroundColor(colors.textSecondary)
                    .padding(FlareSizes.spacingLg)
            }
        }
        .padding(.horizontal, FlareSizes.spacing2md)
        .padding(.bottom, FlareSizes.spacing2sm)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label ?? strings.messageActionSheetLabel)
    }

    private func separator(_ colors: FlareColors) -> some View {
        Divider().frame(height: 1).overlay(colors.borderPrimary).padding(.vertical, FlareSizes.spacingXs)
    }

    static func quickColumns(count: Int, typeSize: DynamicTypeSize) -> Int {
        typeSize >= .xxxLarge ? min(2, count) : count
    }

    private func quickGrid(_ entries: [FlareMessageMenuEntry], _ colors: FlareColors) -> some View {
        let column = GridItem(.flexible(minimum: .zero), spacing: FlareSizes.spacingXs, alignment: .top)
        let columns = Self.quickColumns(count: entries.count, typeSize: typeSize)
        return LazyVGrid(columns: Array(repeating: column, count: columns), spacing: FlareSizes.spacingMd) {
            ForEach(entries) { entry in
                Button { onAction?(entry.id) } label: {
                    VStack(spacing: FlareSizes.spacingSm) {
                        FlareIconImage(name: entry.icon, size: FlareSizes.iconSizeLg)
                            .foregroundColor(colors.primaryText)
                            .frame(width: FlareSizes.componentMessageQuickBlockSize,
                                   height: FlareSizes.componentMessageQuickBlockSize)
                            .background(RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(colors.bgSelected))
                        Text(entry.label)
                            .font(.system(size: quickLabelSize, weight: .medium))
                            .foregroundColor(colors.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!entry.enabled || onAction == nil)
                .accessibilityLabel(entry.label)
            }
        }
        .padding(.top, FlareSizes.spacingSm)
        .padding(.bottom, FlareSizes.spacingLg)
    }

    private func rows(_ entries: [FlareMessageMenuEntry], _ colors: FlareColors, danger: Bool) -> some View {
        ForEach(entries) { entry in
            Button(role: danger ? .destructive : nil) { onAction?(entry.id) } label: {
                HStack(spacing: FlareSizes.spacing2md) {
                    FlareIconImage(name: entry.icon, size: FlareSizes.iconSizeMd)
                        .foregroundColor(danger ? colors.errorText : colors.textSecondary)
                        .frame(width: FlareSizes.iconSizeLg, height: FlareSizes.iconSizeLg)
                    Text(entry.label)
                        .font(.system(size: rowLabelSize, weight: .medium))
                        .foregroundColor(danger ? colors.errorText : colors.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, FlareSizes.spacingMd)
                .padding(.vertical, FlareSizes.spacing2sm)
                .frame(maxWidth: .infinity, minHeight: FlareSizes.componentMessageListRowMinHeight, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(!entry.enabled || onAction == nil)
            .accessibilityLabel(entry.label)
            .overlay(alignment: .top) {
                if entry.id != entries.first?.id {
                    Rectangle().fill(colors.borderPrimary.opacity(0.64))
                        .frame(height: 1)
                        .padding(.leading, 50)
                        .padding(.trailing, FlareSizes.spacingSm)
                        .allowsHitTesting(false)
                }
            }
        }
    }
}
