import SwiftUI

// MARK: - Blocks

/// The semantic colour of a tone as text (`*Text` tokens; neutral is the secondary text).
func pluginToneText(_ tone: PluginTone?, _ colors: FlareColors) -> Color {
    switch tone ?? .neutral {
    case .neutral: return colors.textSecondary
    case .info: return colors.infoText
    case .success: return colors.successText
    case .warning: return colors.warningText
    case .danger: return colors.errorText
    }
}

/// The ground a tone tints (the fill of the pair, faint).
func pluginToneGround(_ tone: PluginTone?, _ colors: FlareColors) -> Color {
    switch tone ?? .neutral {
    case .neutral: return colors.bgTertiary
    case .info: return colors.info.opacity(0.12)
    case .success: return colors.success.opacity(0.12)
    case .warning: return colors.warning.opacity(0.12)
    case .danger: return colors.error.opacity(0.12)
    }
}

/// Label/value rows; a value with a `count` or `duration` format is written in the viewer's words, a toned or
/// unmapped value as its Tag (R3). Reference fields fold into "单号与凭据" after the others, each with a copy key.
struct PluginFieldRows: View {
    let fields: [PluginViewField]
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let split = PluginExperienceRules.splitReferences(fields)
        VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
            ForEach(Array(split.main.enumerated()), id: \.offset) { _, field in
                HStack(alignment: .firstTextBaseline, spacing: FlareSizes.spacingMd) {
                    Text(field.label).foregroundColor(colors.textSecondary)
                        .frame(minWidth: 56, alignment: .leading)
                    PluginFieldValue(field: field)
                }
                .font(.system(size: FlareSizes.fontSizeLg * textScale))
                .accessibilityElement(children: .combine)
            }
            if !split.references.isEmpty { PluginReferenceRows(fields: split.references) }
        }
    }
}

/// R3: the reference fields folded into "单号与凭据" — closed at first, each row with a copy key.
struct PluginReferenceRows: View {
    let fields: [PluginViewField]
    @State private var referencesOpen = false
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
            if !fields.isEmpty {
                Button { referencesOpen.toggle() } label: {
                    HStack(spacing: FlareSizes.spacingXs) {
                        Text(strings.pluginViewReferences)
                            .font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .semibold))
                            .foregroundColor(colors.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        FlareIconImage(name: referencesOpen ? "chevron-up" : "chevron-down", size: FlareSizes.iconSizeSm)
                            .foregroundColor(colors.textTertiary)
                    }
                    .frame(minHeight: FlareSizes.touchTargetMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isHeader)
                .accessibilityValue(referencesOpen ? strings.collapse : strings.expand)
                if referencesOpen {
                    ForEach(Array(fields.enumerated()), id: \.offset) { _, field in
                        let value = PluginFormatRules.text(field.value, field.format, strings)
                        HStack(alignment: .center, spacing: FlareSizes.spacingMd) {
                            Text(field.label).foregroundColor(colors.textSecondary)
                                .frame(minWidth: 56, alignment: .leading)
                            Text(value).foregroundColor(colors.textPrimary).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            IconButtonView(icon: "copy",
                                           accessibilityLabel: strings.pluginViewCopyReference.replacingOccurrences(of: "{label}", with: field.label),
                                           size: .sm) { flarePluginBundleCopy(value) }
                        }
                        .font(.system(size: FlareSizes.fontSizeMd * textScale))
                    }
                }
            }
        }
    }
}

/// A paragraph cut at `maxLines`, with expand / collapse once it overflows.
struct PluginTextBlockView: View {
    let block: PluginTextBlock
    @State private var expanded = false
    @State private var overflows = false
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    private var font: Font {
        switch block.style {
        case .title: return .system(size: FlareSizes.fontSize2xl * textScale, weight: .semibold)
        case .body: return .system(size: FlareSizes.fontSizeLg * textScale)
        case .secondary: return .system(size: FlareSizes.fontSizeMd * textScale)
        }
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let color = block.style == .secondary ? colors.textSecondary : colors.textPrimary
        VStack(alignment: .leading, spacing: FlareSizes.spacing2xs) {
            Text(block.text).font(font).foregroundColor(color)
                .lineLimit(expanded ? nil : block.maxLines)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(GeometryReader { shown in
                    // The whole text at the same width, never drawn: taller than the cut text means it overflows.
                    Text(block.text).font(font).fixedSize(horizontal: false, vertical: true)
                        .frame(width: shown.size.width, alignment: .leading)
                        .hidden()
                        .background(GeometryReader { full in
                            Color.clear
                                .onAppear { measure(full: full.size.height, shown: shown.size.height) }
                                .onChange(of: full.size.height) { measure(full: $0, shown: shown.size.height) }
                                .onChange(of: shown.size.height) { measure(full: full.size.height, shown: $0) }
                        })
                })
            if block.maxLines != nil, overflows || expanded {
                Button { expanded.toggle() } label: {
                    Text(expanded ? strings.collapse : strings.expand)
                        .font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .medium))
                        .foregroundColor(colors.primaryText)
                        .padding(.vertical, FlareSizes.spacing2xs)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func measure(full: CGFloat, shown: CGFloat) {
        guard !expanded else { return }
        let next = full > shown + 0.5
        if next != overflows { overflows = next }
    }
}

/// The options of a choices block, their results and the multiple submit key. Options the limit holds back (`capped`)
/// stay listed, dimmed and not tappable.
struct PluginChoicesBlockView: View {
    let block: PluginChoicesBlock
    let shown: [Int]
    var capped: Set<Int> = []
    let interactive: Bool
    let submitEnabled: Bool
    let submitLoading: Bool
    let onPick: (Int) -> Void
    let onSubmit: () -> Void
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.locale) private var locale

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let chosen = Set(shown)
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            ForEach(block.options) { option in
                row(option, selected: chosen.contains(option.index), colors)
            }
            if let action = block.action, block.multiple, !block.closed {
                ButtonView(label: action.label, variant: action.style == .danger ? .danger : .primary,
                           loading: submitLoading, disabled: !(interactive && submitEnabled), block: true,
                           action: onSubmit)
            }
            if let footer = PluginViewFormat.choicesFooter(block, strings) {
                Text(footer).font(.system(size: FlareSizes.fontSizeSm * textScale)).foregroundColor(colors.textTertiary)
            }
        }
    }

    private func row(_ option: PluginChoice, selected: Bool, _ colors: FlareColors) -> some View {
        let percent = PluginViewFormat.percentText(option, showResults: block.showResults)
        let votes = PluginViewFormat.votesText(option, showResults: block.showResults, strings, locale: locale)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusMd, style: .continuous)
        let held = interactive && capped.contains(option.index)
        return Button { onPick(option.index) } label: {
            HStack(spacing: FlareSizes.spacingSm) {
                if block.multiple && interactive {
                    PluginCheckBox(on: selected)
                }
                Text(option.label)
                    .font(.system(size: FlareSizes.fontSizeLg * textScale, weight: selected ? .medium : .regular))
                    .foregroundColor(colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if selected && !(block.multiple && interactive) {
                    FlareIconImage(name: "check", size: FlareSizes.iconSizeSm * textScale, weight: .semibold)
                        .foregroundColor(colors.primaryText)
                }
                if let percent {
                    Text(percent).font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .semibold).monospacedDigit())
                        .foregroundColor(selected ? colors.primaryText : colors.textSecondary)
                }
                if let votes {
                    Text(votes).font(.system(size: FlareSizes.fontSizeSm * textScale).monospacedDigit())
                        .foregroundColor(colors.textTertiary)
                }
            }
            .padding(.horizontal, FlareSizes.spacingMd)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTargetMin, alignment: .leading)
            .background(alignment: .leading) {
                if block.showResults {
                    GeometryReader { geo in
                        Rectangle().fill(colors.primary.opacity(selected ? 0.16 : 0.08))
                            .frame(width: geo.size.width * CGFloat(min(max(option.percent ?? 0, 0), 100)) / 100)
                    }
                }
            }
            .background(shape.fill(colors.bgSecondary))
            .clipShape(shape)
            .overlay(shape.stroke(selected ? colors.borderSelected : colors.borderPrimary, lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(!interactive || held)
        .opacity(held ? FlareOpacity.disabled : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel([option.label, percent, votes].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The square a multiple choice draws while it can still be changed.
struct PluginCheckBox: View {
    let on: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusXs, style: .continuous)
        ZStack {
            shape.fill(on ? colors.primary : colors.bgPrimary)
            shape.stroke(on ? colors.primary : colors.borderHover, lineWidth: 1.5)
            if on {
                FlareIconImage(name: "check", size: 11, weight: .bold).foregroundColor(.white)
            }
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}

/// A numbered list of entries, its empty text and "see all". A grouped list draws a header row before each entry
/// that opens a group, and an entry of the viewer carries the "我" tag. An entry's parts go number, avatar, name, me,
/// badge, text.
struct PluginEntriesBlockView: View {
    let block: PluginEntriesBlock
    let users: [String: PluginUser]
    var viewerId: String?
    let onSeeAll: (() -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.locale) private var locale

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            if block.items.isEmpty {
                // R8: the block's empty text as the compact empty state.
                if let empty = block.emptyText, !empty.isEmpty {
                    EmptyStateView(title: empty, icon: "clock", compact: true).frame(maxWidth: .infinity)
                }
            } else {
                // Positions, not indices: a grouped list numbers each group from 1, so an index repeats.
                ForEach(Array(block.items.enumerated()), id: \.offset) { _, entry in
                    if let group = entry.group {
                        Text(PluginViewFormat.groupHeader(group, strings, locale: locale))
                            .font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .semibold))
                            .foregroundColor(colors.textSecondary)
                            .padding(.top, FlareSizes.spacingXs)
                            .accessibilityAddTraits(.isHeader)
                    }
                    row(entry, colors)
                }
            }
            if block.more {
                Button { onSeeAll?() } label: {
                    HStack(spacing: FlareSizes.spacing2xs) {
                        Text(PluginViewFormat.seeAll(block.total, strings))
                            .font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .medium))
                        FlareIconImage(name: "chevron-right", size: FlareSizes.fontSizeSm * textScale, weight: .semibold)
                    }
                    .foregroundColor(colors.primaryText)
                    .frame(minHeight: FlareSizes.touchTargetMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(onSeeAll == nil)
            }
        }
    }

    private func row(_ entry: PluginEntry, _ colors: FlareColors) -> some View {
        let name = PluginViewFormat.entryName(entry, resolved: users)
        let me = PluginViewFormat.isMe(entry, viewerId: viewerId)
        return HStack(alignment: .firstTextBaseline, spacing: FlareSizes.spacingSm) {
            if let number = PluginViewFormat.entryNumber(entry, block: block) {
                Text("\(number).")
                    .font(.system(size: FlareSizes.fontSizeMd * textScale).monospacedDigit())
                    .foregroundColor(colors.textTertiary)
                    .frame(minWidth: 20 * textScale, alignment: .trailing)
            }
            if let userId = entry.userId, !userId.isEmpty {
                AvatarView(userId: userId, displayName: name ?? "", avatarURL: users[userId]?.avatarUrl,
                           size: 20 * textScale)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
                    .accessibilityHidden(true)
            }
            if let name {
                Text(name).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .semibold))
                    .foregroundColor(colors.textSecondary)
                    .lineLimit(1)
            }
            if me {
                Text(strings.pluginViewMe)
                    .font(.system(size: FlareSizes.fontSizeXs * textScale, weight: .semibold))
                    .foregroundColor(colors.primaryText)
                    .padding(.horizontal, FlareSizes.spacingXs)
                    .padding(.vertical, FlareSizes.spacing3xs)
                    .background(Capsule().fill(colors.bgSelected))
            }
            if let badge = entry.badge {
                PluginBadgeView(badge: badge)
            }
            Text(entry.text).font(.system(size: FlareSizes.fontSizeLg * textScale))
                .foregroundColor(colors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let timeMs = entry.timeMs {
                Text(PluginViewFormat.dateTime(timeMs, nowMs: PluginViewClock.system.now(), strings,
                                               utcOffsetMinutes: nil))
                    .font(.system(size: FlareSizes.fontSizeSm * textScale).monospacedDigit())
                    .foregroundColor(colors.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The ground of a badge: a 6% tint of the tone over the primary surface; neutral is the tertiary background.
func pluginBadgeGround(_ tone: PluginTone, _ colors: FlareColors) -> Color {
    switch tone {
    case .neutral: return colors.bgTertiary
    case .info: return colors.info.opacity(0.06)
    case .success: return colors.success.opacity(0.06)
    case .warning: return colors.warning.opacity(0.06)
    case .danger: return colors.error.opacity(0.06)
    }
}

/// An entry's or a row's badge as the kit tag (spec rules.badge): the tone's ink on its faint tint over the primary
/// surface (neutral: secondary text on the tertiary background), caption size, one line, a hairline of the ink. It is
/// words, never a control: it reads as part of its item.
struct PluginBadgeView: View {
    let badge: PluginBadge
    @ScaledMetric(relativeTo: .caption) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flarePluginScope) private var scope

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let draw = PluginExperienceRules.statusDraw(text: badge.text, tone: badge.tone, unmapped: badge.unmapped,
                                                    context: "\(scope)badge")
        let tone = draw.tone ?? .neutral
        let ink = pluginToneText(tone, colors)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusSm, style: .continuous)
        Text(draw.unknown ? strings.pluginViewUnknownStatus : draw.text)
            .font(.system(size: FlareTextRoles.caption.fontSize * textScale, weight: .medium))
            .foregroundColor(ink)
            .lineLimit(1)
            .padding(.horizontal, FlareSizes.spacing2xs)
            .padding(.vertical, FlareSizes.spacing3xs)
            .background(ZStack {
                shape.fill(colors.bgPrimary)
                shape.fill(pluginBadgeGround(tone, colors))
            })
            // Decoration only: the edge must not take a tap meant for the row around it.
            .overlay(shape.stroke(ink.opacity(0.18), lineWidth: 1).allowsHitTesting(false))
    }
}

/// A rows block as a list (spec rules.pageRows): one item per key, the first kept — the badge and the first cell,
/// then the other cells joined with " · " — and the row's keys (the block actions it offers) at the item's end. No
/// rows: the block's empty text, else the kit's. The rows page with their page: no load more of their own.
struct PluginRowsBlockView: View {
    let block: PluginRowsBlock
    let clock: PluginViewClock
    let busyActionId: String?
    /// The row whose key last went out: its key spins while `busyActionId` is that action.
    let activeRow: String?
    let enabled: Bool
    var labelRows = false
    /// On a plugin page (rules.pageRows): only there is a row whose only key opens a page the whole row (rules.rowTap);
    /// a card's rows keep their keys, as on the other kits.
    var pageRows = false
    /// The host's names for the user ids person cells carry (spec rules.rowsIcon: a name, never the id).
    var users: [String: PluginUser] = [:]
    /// R8: the page's create action under the empty state.
    var emptyAction: AnyView? = nil
    let onKey: (PluginRowKey, PluginRow) -> Void
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flarePluginClearFilters) private var clearFilters

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let rows = PluginViewFormat.rowsOnce(block.rows).map { PluginViewFormat.namedRow($0, resolved: users) }
        if rows.isEmpty, let clearFilters {
            // 5.8: nothing under the filter: say so and offer to clear it.
            EmptyStateView(title: strings.pluginViewFilterEmpty, icon: block.icon ?? "clock",
                           actions: AnyView(ButtonView(label: strings.pluginViewClearFilter, variant: .secondary, size: .sm,
                                                       action: clearFilters)),
                           compact: true)
                .frame(maxWidth: .infinity)
        } else if rows.isEmpty {
            let empty = block.emptyText.flatMap { $0.isEmpty ? nil : $0 } ?? strings.pluginViewEmpty
            EmptyStateView(title: empty, icon: block.icon ?? "clock", actions: emptyAction, compact: true)
                .frame(maxWidth: .infinity)
        } else {
            let now = clock.now()
            let days = PluginViewFormat.rowDayHeadings(
                PluginRowsBlock(columns: block.columns, rows: rows, groupByDay: block.groupByDay),
                nowMs: now, strings, utcOffsetMinutes: clock.utcOffsetMinutes)
            // 5.8: a day heading sticks to the page's top edge while its rows scroll under it (as Vue, Compose); the
            // heading's own ground hides the rows passing behind it.
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                ForEach(Self.daySections(days, count: rows.count), id: \.self) { section in
                    Section {
                        ForEach(section, id: \.self) { position in
                            if position > 0 && days[position] == nil { PluginDivider() }
                            line(rows[position], position: position, count: rows.count, now: now, colors)
                        }
                    } header: {
                        if let first = section.first, let day = days[first] {
                            Text(day)
                                .font(.system(size: FlareSizes.fontSizeSm * textScale, weight: .semibold))
                                .foregroundColor(colors.textSecondary)
                                .padding(.top, first == 0 ? 0 : FlareSizes.spacingMd)
                                .padding(.bottom, FlareSizes.spacingXs)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(colors.bgPrimary)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }
            }
        }
    }

    /// The row positions grouped under their day headings: a new group starts at each heading (the first group has
    /// none when the rows are not grouped by day).
    static func daySections(_ days: [String?], count: Int) -> [[Int]] {
        (0..<count).reduce(into: [[Int]]()) { sections, position in
            if sections.isEmpty || days[position] != nil { sections.append([position]) } else { sections[sections.count - 1].append(position) }
        }
    }

    @ViewBuilder
    private func line(_ row: PluginRow, position: Int, count rowCount: Int, now: Int64, _ colors: FlareColors) -> some View {
        tappable(row, colors) {
            if block.icon != nil && !labelRows {
                record(row, line: PluginViewFormat.recordLine(block, row, nowMs: now, strings,
                                                              utcOffsetMinutes: clock.utcOffsetMinutes), colors)
            } else {
                item(row, lines: PluginViewFormat.rowLines(block, row, nowMs: now, strings,
                                                           utcOffsetMinutes: clock.utcOffsetMinutes), colors)
            }
        }
        .padding(.top, position == 0 ? 0 : FlareSizes.spacingSm)
        .padding(.bottom, position == rowCount - 1 ? 0 : FlareSizes.spacingSm)
    }

    private func rowTap(_ row: PluginRow) -> PluginRowKey? {
        Self.rowTap(block, row, pageRows: pageRows, labelRows: labelRows)
    }

    /// rules.rowTap on a page's list only (Vue `rows-layout="list"` without label rows, Compose's page rows).
    static func rowTap(_ block: PluginRowsBlock, _ row: PluginRow, pageRows: Bool, labelRows: Bool) -> PluginRowKey? {
        pageRows && !labelRows ? PluginViewFormat.rowTap(block, row) : nil
    }

    /// R2.3 (rules.rowTap): a row whose only key opens a page is one button that runs it, ending with a 16 chevron;
    /// it is off while the view is busy.
    @ViewBuilder
    private func tappable<Content: View>(_ row: PluginRow, _ colors: FlareColors,
                                         @ViewBuilder _ content: () -> Content) -> some View {
        if let tap = rowTap(row) {
            Button { onKey(tap, row) } label: {
                HStack(spacing: FlareSizes.spacingSm) {
                    content()
                    // The row that ran its action spins in place of the chevron, as its key would.
                    if Self.spins(tap, row: row, busyActionId: busyActionId, activeRow: activeRow) {
                        ProgressView().controlSize(.small)
                    } else {
                        FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm)
                            .foregroundColor(colors.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!enabled)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        } else {
            content()
        }
    }

    /// A row key spins while its action is busy and it is the row that ran it: several rows share an action id.
    static func spins(_ key: PluginRowKey, row: PluginRow, busyActionId: String?, activeRow: String?) -> Bool {
        busyActionId == key.action.id && activeRow == row.key
    }

    /// §4.7 / 5.8: a record row — the icon in a 36 circle, the title over its line, the value with its Tags at the end;
    /// its keys follow as on any row.
    private func record(_ row: PluginRow, line: PluginRecordLine, _ colors: FlareColors) -> some View {
        let keys = rowTap(row) == nil ? PluginViewFormat.rowKeys(block, row) : []
        let income = line.value.trimmingCharacters(in: .whitespaces).hasPrefix("+")
        return HStack(spacing: FlareSizes.spacingMd) {
            HStack(spacing: FlareSizes.spacingMd) {
                FlareIconImage(name: PluginViewFormat.recordIcon(block.icon, value: line.value), size: FlareSizes.iconSizeMd)
                    .foregroundColor(income ? colors.successText : colors.textSecondary)
                    .frame(width: FlareSizes.componentRecordIconSize, height: FlareSizes.componentRecordIconSize)
                    .background(Circle().fill(income ? colors.success.opacity(FlareOpacity.tintWeak) : colors.bgTertiary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                    HStack(spacing: FlareSizes.spacingXs) {
                        Text(line.title).font(.system(size: FlareSizes.fontSizeXl * textScale))
                            .foregroundColor(colors.textPrimary).lineLimit(1)
                        if let badge = row.badge { PluginBadgeView(badge: badge) }
                    }
                    if let secondary = line.line {
                        Text(secondary).font(.system(size: FlareSizes.fontSizeSm * textScale))
                            .foregroundColor(colors.textTertiary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: FlareSizes.spacing3xs) {
                    Text(PluginViewFormat.signedValue(line.value))
                        .font(.system(size: FlareSizes.fontSize2xl * textScale, weight: .semibold).monospacedDigit())
                        .foregroundColor(income ? colors.successText : colors.textPrimary)
                        .lineLimit(1)
                    ForEach(Array(line.tags.enumerated()), id: \.offset) { _, cell in
                        PluginBadgeView(badge: PluginBadge(text: cell.text, tone: cell.tone ?? .neutral, unmapped: cell.unmapped))
                    }
                }
            }
            // The record reads as one item; its keys stay their own controls.
            .accessibilityElement(children: .combine)
            if !keys.isEmpty {
                HStack(spacing: FlareSizes.spacingXs) {
                    ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                        let spinning = Self.spins(key, row: row, busyActionId: busyActionId, activeRow: activeRow)
                        ButtonView(label: key.action.label, variant: PluginViewFormat.variant(key.action), size: .sm,
                                   loading: spinning, disabled: !enabled && !spinning) { onKey(key, row) }
                    }
                }
                .fixedSize()
            }
        }
        .frame(minHeight: FlareSizes.componentRecordRowHeight)
    }

    private func item(_ row: PluginRow, lines: PluginRowLines, _ colors: FlareColors) -> some View {
        let keys = rowTap(row) == nil ? PluginViewFormat.rowKeys(block, row) : []
        return HStack(spacing: FlareSizes.spacingSm) {
            VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                if labelRows, let label = block.columns.first?.label, !label.isEmpty {
                    Text(label).font(.system(size: FlareSizes.fontSizeSm * textScale)).foregroundColor(colors.textSecondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: FlareSizes.spacingXs) {
                    if let badge = row.badge { PluginBadgeView(badge: badge) }
                    Text(lines.primary)
                        .font(.system(size: FlareSizes.fontSizeMd * textScale).monospacedDigit())
                        .foregroundColor(colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    // R3: a cell with a tone (a status column) draws its Tag on the item.
                    ForEach(Array(row.cells.enumerated()).filter { $0.element.tone != nil || $0.element.unmapped }, id: \.offset) { _, cell in
                        PluginBadgeView(badge: PluginBadge(text: cell.text, tone: cell.tone ?? .neutral, unmapped: cell.unmapped))
                    }
                }
                if labelRows {
                    PluginFieldRows(fields: PluginViewFormat.rowFields(block, row, nowMs: clock.now(), strings, utcOffsetMinutes: clock.utcOffsetMinutes))
                } else if let secondary = lines.secondary {
                    Text(secondary)
                        .font(.system(size: FlareSizes.fontSizeSm * textScale))
                        .foregroundColor(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // The badge and the cells read as one item, in drawing order; the keys stay their own controls.
            .accessibilityElement(children: .combine)
            if !keys.isEmpty {
                HStack(spacing: FlareSizes.spacingXs) {
                    ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                        let spinning = Self.spins(key, row: row, busyActionId: busyActionId, activeRow: activeRow)
                        ButtonView(label: key.action.label, variant: PluginViewFormat.variant(key.action), size: .sm,
                                   loading: spinning, disabled: !enabled && !spinning) { onKey(key, row) }
                    }
                }
                .fixedSize()
            }
        }
    }
}

/// One row per group: overlapping avatars, the label and the count in the group's tone.
struct PluginPeopleBlockView: View {
    let block: PluginPeopleBlock
    let users: [String: PluginUser]
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let side = 24 * textScale
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            ForEach(Array(block.groups.enumerated()), id: \.offset) { _, group in
                HStack(spacing: FlareSizes.spacingSm) {
                    if !group.userIds.isEmpty {
                        HStack(spacing: -side / 3) {
                            ForEach(group.userIds, id: \.self) { userId in
                                let user = PluginViewFormat.user(userId, resolved: users)
                                AvatarView(userId: userId, displayName: user.name, avatarURL: user.avatarUrl, size: side)
                                    .overlay(Circle().stroke(colors.bgPrimary, lineWidth: 1.5))
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    Text(group.label).font(.system(size: FlareSizes.fontSizeMd * textScale))
                        .foregroundColor(pluginToneText(group.tone, colors))
                    Text(String(group.count))
                        .font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .semibold).monospacedDigit())
                        .foregroundColor(pluginToneText(group.tone, colors))
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// A badge, after its label; a value outside the plugin's values reads the unknown status (R3).
struct PluginStatusBlockView: View {
    let block: PluginStatusBlock
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flarePluginScope) private var scope

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacingSm) {
            if let label = block.label, !label.isEmpty {
                Text(label).font(.system(size: FlareSizes.fontSizeMd * textScale)).foregroundColor(colors.textSecondary)
            }
            // R3: the one Tag look (``PluginBadgeView``), the unknown status for a value outside the declared ones.
            PluginBadgeView(badge: PluginBadge(text: block.text, tone: block.tone, unmapped: block.unmapped))
                .fixedSize()
                .environment(\.flarePluginScope, "\(scope)status:\(block.label ?? ""):")
        }
        .accessibilityElement(children: .combine)
    }
}

/// A bar with "value/total".
struct PluginProgressBlockView: View {
    let block: PluginProgressBlock
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let text = PluginViewFormat.progressText(block)
        VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
            HStack {
                if let label = block.label, !label.isEmpty {
                    Text(label).font(.system(size: FlareSizes.fontSizeMd * textScale)).foregroundColor(colors.textSecondary)
                }
                Spacer(minLength: FlareSizes.spacingSm)
                Text(text).font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .semibold).monospacedDigit())
                    .foregroundColor(colors.textPrimary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(colors.bgTertiary)
                    Capsule().fill(colors.primary)
                        .frame(width: geo.size.width * CGFloat(min(max(block.percent, 0), 100)) / 100)
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(block.label ?? "")
        .accessibilityValue(text)
    }
}

/// An instant or a range in the device zone, and its countdown.
struct PluginTimeBlockView: View {
    let block: PluginTimeBlock
    let clock: PluginViewClock
    @State private var nowMs: Int64
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    init(block: PluginTimeBlock, clock: PluginViewClock) {
        self.block = block; self.clock = clock
        self._nowMs = State(initialValue: clock.now())
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let text = PluginViewFormat.timeText(atMs: block.atMs, endMs: block.endMs, nowMs: nowMs, strings,
                                             utcOffsetMinutes: clock.utcOffsetMinutes)
        let countdown = block.countdown ? PluginViewFormat.countdown(atMs: block.atMs, nowMs: nowMs, strings) : nil
        HStack(alignment: .firstTextBaseline, spacing: FlareSizes.spacingSm) {
            if let label = block.label, !label.isEmpty {
                Text(label).font(.system(size: FlareSizes.fontSizeMd * textScale)).foregroundColor(colors.textSecondary)
            }
            Text(text).font(.system(size: FlareSizes.fontSizeLg * textScale).monospacedDigit())
                .foregroundColor(colors.textPrimary)
            Spacer(minLength: 0)
            if let countdown {
                Text(countdown.text)
                    .font(.system(size: FlareSizes.fontSizeSm * textScale, weight: .medium).monospacedDigit())
                    .foregroundColor(countdown.refreshMs == nil ? colors.textTertiary : colors.warningText)
            }
        }
        .accessibilityElement(children: .combine)
        .task(id: block) { await tick() }
    }

    /// Redraws the countdown when its text turns over; a fixed test clock never ticks.
    private func tick() async {
        guard block.countdown, clock.nowMs == nil else { return }
        while !Task.isCancelled {
            let now = clock.now()
            if now != nowMs { nowMs = now }
            guard let delay = PluginViewFormat.countdownDelay(atMs: block.atMs, nowMs: now) else { return }
            await flarePluginSleep(ms: delay)
        }
    }
}

struct PluginDivider: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        Rectangle().fill(FlareColors.of(scheme, brand: flareBrandTheme).borderSecondary).frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// A tinted note.
struct PluginNoteBlockView: View {
    let block: PluginNoteBlock
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if block.tone == .info {
            // R1: an info note is a caption in the secondary text, no ground.
            Text(block.text)
                .font(.system(size: FlareTextRoles.caption.fontSize * textScale))
                .foregroundColor(colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(block.text)
                .font(.system(size: FlareSizes.fontSizeMd * textScale))
                .foregroundColor(block.tone == nil || block.tone == .neutral ? colors.textSecondary : pluginToneText(block.tone, colors))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, FlareSizes.spacingSm).padding(.vertical, FlareSizes.spacingXs)
                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusSm, style: .continuous)
                    .fill(pluginToneGround(block.tone, colors)))
        }
    }
}

private struct FlarePluginHoistsBarKey: EnvironmentKey { static let defaultValue = false }
private struct FlarePluginScopeKey: EnvironmentKey { static let defaultValue = "" }
private struct FlarePluginClearFiltersKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }

extension EnvironmentValues {
    /// 5.8: set while a page filter is applied — an empty list says "这个筛选下没有记录" with "清除筛选" running it.
    var flarePluginClearFilters: (() -> Void)? {
        get { self[FlarePluginClearFiltersKey.self] }
        set { self[FlarePluginClearFiltersKey.self] = newValue }
    }

    /// R3: what a development warning about a plugin value names before its path — "pluginId page " on a page.
    var flarePluginScope: String {
        get { self[FlarePluginScopeKey.self] }
        set { self[FlarePluginScopeKey.self] = newValue }
    }

    /// The task bar's keys go up in ``PluginPageChrome`` on every device: the host draws them (see `FlareAccountView`).
    var flarePluginHoistsBar: Bool {
        get { self[FlarePluginHoistsBarKey.self] }
        set { self[FlarePluginHoistsBarKey.self] = newValue }
    }
}
