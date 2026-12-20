import SwiftUI

// MARK: - SearchResults

/// Global search results — grouped contacts / groups / messages with query highlight.
/// Spec: Search/SearchResults (`SearchResultsView`).
public struct SearchResultsView: View {
    private let groups: [SearchResultGroup]
    private let query: String
    private let onOpen: ((SearchResultItem) -> Void)?
    private let onViewAll: ((SearchResultKind) -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(groups: [SearchResultGroup], query: String,
                onOpen: ((SearchResultItem) -> Void)? = nil, onViewAll: ((SearchResultKind) -> Void)? = nil) {
        self.groups = groups; self.query = query; self.onOpen = onOpen; self.onViewAll = onViewAll
    }

    private var nonEmpty: [SearchResultGroup] { groups.filter { !$0.items.isEmpty } }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if nonEmpty.isEmpty {
            EmptyStateView(title: strings.searchEmpty, description: strings.searchEmptyHint, icon: "search")
                .frame(maxWidth: .infinity).padding(.vertical, 32)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(nonEmpty) { g in section(colors, g) }
            }
        }
    }

    private func section(_ colors: FlareColors, _ g: SearchResultGroup) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            SearchGroupHeading(label: g.label)
            ForEach(g.items) { item in
                SearchResultRowView(row: .hit(item.kind, item.id), title: item.title, subtitle: item.subtitle,
                                    meta: item.meta, avatarURL: item.avatarURL, avatarLocalPath: item.avatarLocalPath, icon: item.icon, query: query,
                                    open: { onOpen?(item) })
            }
            if let more = g.moreText(strings) {
                Button { onViewAll?(g.kind) } label: {
                    Text(more).font(.system(size: FlareSizes.fontSizeMd, weight: .medium))
                        .foregroundColor(colors.primaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18)
                        .frame(minHeight: FlareSizes.touchTargetMin)
                }.buttonStyle(.plain)
            }
        }
    }

    /// A message's words around its first hit: up to 24 characters before it and at least 128 in all, "…" on a cut
    /// side (the Vue kit's `excerpt`), so a hit near the end of a long message is still in view. Characters are
    /// grapheme clusters: an emoji is never cut in half. Text of 128 characters or fewer, or without a hit, is whole.
    static func excerpt(_ text: String, query: String) -> String {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, text.count > 128, let hit = text.range(of: q, options: .caseInsensitive) else { return text }
        let chars = Array(text)
        let at = text.distance(from: text.startIndex, to: hit.lowerBound)
        let start = max(0, at - 24)
        let end = min(chars.count, max(start + 128, at + text.distance(from: hit.lowerBound, to: hit.upperBound) + 24))
        return (start > 0 ? "…" : "") + String(chars[start..<end]) + (end < chars.count ? "…" : "")
    }
}

struct SearchGroupHeading: View {
    let label: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.searchPresentation) private var presentation
    @ScaledMetric(relativeTo: .caption) private var scale: CGFloat = 1

    var body: some View {
        let role = presentation.palette ? FlareTextRoles.caption : FlareTextRoles.section
        Text(label)
            .font(.system(size: role.fontSize * scale, weight: .medium))
            .foregroundColor(FlareColors.of(scheme, brand: brand).textSecondary)
            .frame(maxWidth: .infinity, minHeight: (presentation.palette ? 18 : 20) * scale, alignment: .leading)
            .padding(.horizontal, presentation.palette ? 10 : 18)
            .padding(.top, presentation.palette ? 12 : 18)
            .padding(.bottom, 5)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One geometry for recent chats, shortcuts, local hits and the explicit directory action.
struct SearchResultRowView: View {
    let row: SearchRow
    let title: String
    var subtitle: String?
    var meta: String?
    var avatarURL: String?
    var avatarLocalPath: String? = nil
    var group = false
    var icon: String?
    var query = ""
    let open: () -> Void

    @Environment(\.searchPresentation) private var presentation
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    private var palette: Bool { presentation.palette }
    private var selected: Bool { presentation.selection == row }
    private var message: Bool {
        if case .hit(.message, _) = row { return true }
        return false
    }
    // The conversation history includes timestamps. Global hits use that space for the excerpt.
    private var visibleMeta: String? { message && !presentation.conversationSearch ? nil : meta }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let titleRole = palette ? FlareTextRoles.listRow : FlareTextRoles.listRowMobile
        let tint = selected ? colors.primaryText : colors.textSecondary
        Button(action: open) {
            HStack(spacing: palette ? 11 : message ? 10 : 9) {
                leading(palette || selected ? tint : colors.textPrimary)
                VStack(alignment: .leading, spacing: 3) {
                    highlighted(title, colors)
                        .font(.system(size: titleRole.fontSize * scale, weight: selected ? .semibold : .regular))
                        .foregroundColor(selected ? colors.primaryText : colors.textPrimary)
                        .lineLimit(1)
                        .frame(minHeight: titleRole.fontSize * titleRole.lineHeight * scale)
                    if let subtitle, !subtitle.isEmpty {
                        highlighted(message ? SearchResultsView.excerpt(subtitle, query: query) : subtitle, colors)
                            .font(.system(size: FlareTextRoles.body.fontSize * scale))
                            .foregroundColor(colors.textSecondary)
                            .lineLimit(message && presentation.conversationSearch ? 2 : 1)
                            .truncationMode(.tail)
                            .frame(minHeight: FlareTextRoles.body.fontSize * FlareTextRoles.body.lineHeight * scale)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let meta = visibleMeta, !meta.isEmpty {
                    Text(meta)
                        .font(.system(size: FlareSizes.fontSizeMd * scale))
                        .foregroundColor(colors.textSecondary).lineLimit(1)
                }
                IconView("chevron-right", size: FlareSizes.iconSizeSm, color: tint)
                    .flipsForRightToLeftLayoutDirection(true)
            }
            .padding(.horizontal, palette ? 12 : 18)
            .padding(.vertical, palette ? 7 : 12)
            .frame(minHeight: palette ? 54 : FlareSizes.componentListRowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(RoundedRectangle(cornerRadius: 9).fill(selected ? colors.bgSelected : .clear))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel([title, subtitle, visibleMeta].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
        .onHover { if $0 { presentation.hover?(row) } }
        .id(row)
    }

    @ViewBuilder
    private func leading(_ tint: Color) -> some View {
        let size = palette ? 36 : FlareSizes.componentListAvatarSize
        switch row {
        case .recent(let id), .hit(.contact, let id), .hit(.group, let id):
            AvatarView(userId: id, displayName: title, avatarURL: avatarURL, localPath: avatarLocalPath, size: size,
                       group: group || row == .hit(.group, id))
        case .hit(.service, _): IconView(icon ?? "plugin", size: FlareSizes.iconSizeMd, color: tint)
        case .hit(.message, _):
            IconView("chats", size: FlareSizes.iconSizeMd, color: tint)
        case .lookup: IconView("globe", size: FlareSizes.iconSizeMd, color: tint)
        case .addFriend: IconView("person-add", size: FlareSizes.iconSizeMd, color: tint)
        case .services: IconView("mini-app", size: FlareSizes.iconSizeMd, color: tint)
        }
    }

    private func highlighted(_ s: String, _ colors: FlareColors) -> Text {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return Text(s) }
        var result = Text("")
        var remainder = Substring(s)
        while let range = remainder.range(of: q, options: .caseInsensitive) {
            let before = remainder[remainder.startIndex..<range.lowerBound]
            if !before.isEmpty { result = result + Text(String(before)) }
            result = result + Text(String(remainder[range])).foregroundColor(colors.primaryText)
                .fontWeight(.semibold).underline(selected)
            remainder = remainder[range.upperBound...]
        }
        if !remainder.isEmpty { result = result + Text(String(remainder)) }
        return result
    }
}
