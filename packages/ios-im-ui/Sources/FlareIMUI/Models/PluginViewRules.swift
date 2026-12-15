import Foundation

// The rules the plugin components share with the other kits (`spec/plugin-view-vectors.json` → rules): names for
// unresolved users, the copy of choices, time and countdowns, the optimistic choices state and the form's light
// check. Pure, so the vectors run against them directly; the views only draw what these return.

/// What the plugin view formats time against: now, and the zone (nil: the device zone at each instant). Plugin times
/// are the server's clock, so the running now is the server's too (``FlareServerClock``); tests pin `nowMs`.
struct PluginViewClock: Equatable, Sendable {
    var nowMs: Int64?
    var utcOffsetMinutes: Int?

    static let system = PluginViewClock(nowMs: nil, utcOffsetMinutes: nil)

    func now() -> Int64 { nowMs ?? FlareServerClock.nowMs() }
}

/// A countdown's text and when to draw it again (nil once the moment has passed).
struct PluginCountdown: Equatable, Sendable {
    let text: String
    let refreshMs: Int?
}

/// One local calendar minute.
struct PluginWallClock: Equatable, Sendable {
    let year: Int, month: Int, day: Int, hour: Int, minute: Int
}

enum PluginViewFormat {
    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// The name drawn for a user id the host could not resolve: the id's tail, ``flareIdTail(_:)`` (its last 4
    /// scalars).
    static func fallbackName(_ userId: String) -> String {
        flareIdTail(userId)
    }

    /// The user drawn for an id: the host's answer, else initials over the fallback name.
    static func user(_ userId: String, resolved: [String: PluginUser]) -> PluginUser {
        resolved[userId] ?? PluginUser(name: fallbackName(userId))
    }

    /// An entry's name: its own, else the resolved user's, else the fallback; nil when it names no one.
    static func entryName(_ entry: PluginEntry, resolved: [String: PluginUser]) -> String? {
        if let name = entry.name, !name.isEmpty { return name }
        guard let userId = entry.userId, !userId.isEmpty else { return nil }
        return user(userId, resolved: resolved).name
    }

    /// The user ids a view names whose names come from the host.
    static func userIds(in view: PluginViewModel) -> [String] {
        var ids: [String] = []
        for block in PluginBlockWalk.flat(view.blocks) {
            switch block {
            case .people(let people):
                for group in people.groups { for id in group.userIds where !ids.contains(id) { ids.append(id) } }
            case .entries(let entries):
                for entry in entries.items {
                    if let id = entry.userId, !id.isEmpty, (entry.name ?? "").isEmpty, !ids.contains(id) { ids.append(id) }
                }
            case .rows(let rows):
                for row in rows.rows {
                    for cell in row.cells {
                        if case .person(let id)? = cell.format, !id.isEmpty, !ids.contains(id) { ids.append(id) }
                    }
                }
            default: break
            }
        }
        return ids
    }

    /// "N 票" for an option or a group, in the locale's plural form ("1 vote").
    static func votes(_ count: Int, _ strings: FlareStrings, locale: Locale = .current) -> String {
        strings.pluginViewVotesText(count, locale: locale)
    }

    static func needsConnection(_ view: PluginViewModel, hasDetail: Bool) -> Bool {
        guard view.available, !view.readOnly else { return false }
        if !view.actions.isEmpty || !view.menuActions.isEmpty || (view.detail && hasDetail) { return true }
        return PluginBlockWalk.flat(view.blocks).contains { block in
            switch block {
            case .choices(let choices): return !choices.closed && choices.action != nil
            case .rows(let rows): return !rows.actions.isEmpty
            case .hero(let hero): return !hero.actions.isEmpty
            case .banner(let banner): return banner.action != nil
            case .qr(let qr): return qr.refreshOperation != nil
            default: return false
            }
        }
    }

    static func seeAll(_ total: Int, _ strings: FlareStrings) -> String {
        strings.pluginViewSeeAll.replacingOccurrences(of: "{count}", with: String(total))
    }

    /// Whether a card draws its own view details key (spec rules.detailKey): the view has a detail, is available and is
    /// not embedded, no entries block shows its see all and it has no rows block. The card also needs an `onOpenDetail`.
    static func showsDetailKey(_ view: PluginViewModel, embedded: Bool) -> Bool {
        guard view.detail, view.available, !view.readOnly, !embedded, view.rowsBlock == nil else { return false }
        return !view.blocks.contains { if case .entries(let entries) = $0 { return entries.more }; return false }
    }

    /// The inputs a page shows as its filters (spec rules.rows, filterInputs), in the view's input order: the ones its
    /// rows block lists in `filters` (unknown ids ignored), or every input when the block lists none; the others
    /// belong to action forms.
    static func filterInputs(_ view: PluginViewModel) -> [PluginInput] {
        guard let listed = view.rowsBlock?.filters else { return view.inputs }
        let ids = Set(listed)
        return view.inputs.filter { ids.contains($0.id) }
    }

    /// A grouped entries block's header row (spec rules.entriesGrouped): the label, "N 票" when the group has a count
    /// and "P%" when it has a percent, joined with " · ".
    static func groupHeader(_ group: PluginEntryGroup, _ strings: FlareStrings, locale: Locale = .current) -> String {
        var parts = [group.label]
        if let count = group.count { parts.append(votes(count, strings, locale: locale)) }
        if let percent = group.percent { parts.append("\(percent)%") }
        return parts.joined(separator: " · ")
    }

    /// The entry's number: none when the block is not numbered (a grouped poll list never is).
    static func entryNumber(_ entry: PluginEntry, block: PluginEntriesBlock) -> String? {
        block.numbered ? String(entry.index) : nil
    }

    /// The entry names the viewer: it carries the "我" tag.
    static func isMe(_ entry: PluginEntry, viewerId: String?) -> Bool {
        guard let viewerId, !viewerId.isEmpty, let userId = entry.userId else { return false }
        return userId == viewerId
    }

    /// The words of an unavailable reason.
    static func reasonText(_ reason: PluginUnavailableReason, _ strings: FlareStrings) -> String {
        switch reason {
        case .disabled: return strings.pluginViewUnavailableDisabled
        case .notInstalled: return strings.pluginViewUnavailableNotInstalled
        case .noPermission: return strings.pluginViewUnavailableNoPermission
        case .unsupportedPlatform: return strings.pluginViewUnavailableUnsupportedPlatform
        case .incompatibleVersion: return strings.pluginViewUnavailableIncompatibleVersion
        case .catalogUnreachable: return strings.pluginViewUnavailableCatalogUnreachable
        case .unboundCopy: return strings.pluginViewUnavailableUnboundCopy
        case .upgradeRequired: return strings.pluginViewUnavailableUpgradeRequired
        }
    }

    /// The card's reason line (spec rules.unavailableReason): an unavailable view says why, after the envelope's
    /// `displayName` ("投票 · 插件已停用"); a read-only copy says so; no reason, no line.
    static func reasonLine(_ view: PluginViewModel, displayName: String?, _ strings: FlareStrings) -> String? {
        guard let reason = view.unavailableReason else { return nil }
        if reason == .unboundCopy { return reasonText(reason, strings) }
        guard !view.available else { return nil }
        let name = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? reasonText(reason, strings) : "\(name) · \(reasonText(reason, strings))"
    }

    /// The line under a choices block: the limit while it can be chosen ("最多选 2 项"), then ended. The block's
    /// `total` is only the denominator of the shares (a voter count or the sum of the counts): the kit cannot tell
    /// people from votes, so it never draws it; "N 票" is for options, and how many took part is the plugin's to say.
    static func choicesFooter(_ block: PluginChoicesBlock, _ strings: FlareStrings) -> String? {
        var parts: [String] = []
        if let cap = block.cap, block.action != nil, !block.closed {
            parts.append(strings.pluginViewMaxSelections.replacingOccurrences(of: "{n}", with: String(cap)))
        }
        if block.closed { parts.append(strings.pluginViewEnded) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func percentText(_ option: PluginChoice, showResults: Bool) -> String? {
        guard showResults, let percent = option.percent else { return nil }
        return "\(percent)%"
    }

    static func votesText(_ option: PluginChoice, showResults: Bool, _ strings: FlareStrings,
                          locale: Locale = .current) -> String? {
        guard showResults, let count = option.count else { return nil }
        return votes(count, strings, locale: locale)
    }

    /// A number as a progress block writes it: whole numbers without a fraction.
    static func number(_ value: Double) -> String {
        if value.rounded() == value, abs(value) < 1e15 { return String(Int64(value)) }
        var text = String(format: "%.2f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    static func progressText(_ block: PluginProgressBlock) -> String { "\(number(block.value))/\(number(block.total))" }

    /// style danger → the danger key, primary → the primary key, none → the secondary key.
    static func variant(_ action: PluginViewAction) -> FlareButtonVariant {
        switch action.style {
        case .danger: return .danger
        case .primary: return .primary
        case nil: return .secondary
        }
    }

    // MARK: Time

    static func wallClock(_ ms: Int64, utcOffsetMinutes: Int?) -> PluginWallClock {
        let date = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
        let offset = utcOffsetMinutes.map { $0 * 60 } ?? TimeZone.current.secondsFromGMT(for: date)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: offset) ?? .current
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return PluginWallClock(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1, hour: c.hour ?? 0,
                               minute: c.minute ?? 0)
    }

    private static func pad2(_ n: Int) -> String { n < 10 ? "0\(n)" : String(n) }

    /// Renders a date-time pattern: y year, M month, MMM Jan..Dec, d day, HH hour, mm minute; the rest is literal.
    static func render(_ pattern: String, _ at: PluginWallClock) -> String {
        let chars = Array(pattern)
        var out = ""
        var i = 0
        while i < chars.count {
            let c = chars[i]
            guard "yMdHm".contains(c) else { out.append(c); i += 1; continue }
            var j = i
            while j < chars.count, chars[j] == c { j += 1 }
            let run = String(chars[i..<j])
            switch run {
            case "y": out += String(at.year)
            case "M": out += String(at.month)
            case "MMM": out += months[max(0, min(11, at.month - 1))]
            case "d": out += String(at.day)
            case "HH": out += pad2(at.hour)
            case "mm": out += pad2(at.minute)
            default: out += run
            }
            i = j
        }
        return out
    }

    /// One instant as the time blocks write it: the year only outside the current one.
    static func dateTime(_ ms: Int64, nowMs: Int64, _ strings: FlareStrings, utcOffsetMinutes: Int?) -> String {
        let at = wallClock(ms, utcOffsetMinutes: utcOffsetMinutes)
        let now = wallClock(nowMs, utcOffsetMinutes: utcOffsetMinutes)
        return render(at.year == now.year ? strings.pluginViewDateTimeFormat : strings.pluginViewDateTimeYearFormat, at)
    }

    /// What a hidden value reads as (a maskable hero).
    static let maskedValue = "••••"

    /// The date part of a date-time pattern ("M月d日 HH:mm" → "M月d日").
    static func datePattern(_ pattern: String) -> String {
        var p = pattern.replacingOccurrences(of: #"[\s,]*HH:mm[\s,]*"#, with: " ", options: .regularExpression)
        p = p.replacingOccurrences(of: #"[\s,]+$"#, with: "", options: .regularExpression)
        return p.trimmingCharacters(in: .whitespaces)
    }

    /// The day headings of a page list grouped by day (spec rules.rowsGroupByDay): one per row, present on the first
    /// row of each day — today, yesterday, else the date — by the row's first time column; a row without a time
    /// starts no group.
    static func rowDayHeadings(_ block: PluginRowsBlock, nowMs: Int64, _ strings: FlareStrings,
                               utcOffsetMinutes: Int?) -> [String?] {
        guard block.groupByDay, let column = block.columns.firstIndex(where: { $0.format == .time }) else {
            return block.rows.map { _ in nil }
        }
        func key(_ c: PluginWallClock) -> String { "\(c.year)-\(c.month)-\(c.day)" }
        let now = wallClock(nowMs, utcOffsetMinutes: utcOffsetMinutes)
        let today = key(now)
        let yesterday = key(wallClock(nowMs - 86_400_000, utcOffsetMinutes: utcOffsetMinutes))
        var previous: String?
        return block.rows.map { row in
            guard column < row.cells.count, let ms = row.cells[column].timeMs else { return nil }
            let at = wallClock(ms, utcOffsetMinutes: utcOffsetMinutes)
            let day = key(at)
            if day == previous { return nil }
            previous = day
            if day == today { return strings.accountToday }
            if day == yesterday { return strings.accountYesterday }
            return render(datePattern(at.year == now.year ? strings.pluginViewDateTimeFormat
                                                          : strings.pluginViewDateTimeYearFormat), at)
        }
    }

    /// A time block's text: an instant, a range on one day ("…14:00–15:00") or across days ("… – …").
    static func timeText(atMs: Int64, endMs: Int64?, nowMs: Int64, _ strings: FlareStrings,
                         utcOffsetMinutes: Int?) -> String {
        let start = dateTime(atMs, nowMs: nowMs, strings, utcOffsetMinutes: utcOffsetMinutes)
        guard let endMs else { return start }
        let a = wallClock(atMs, utcOffsetMinutes: utcOffsetMinutes)
        let b = wallClock(endMs, utcOffsetMinutes: utcOffsetMinutes)
        if a.year == b.year, a.month == b.month, a.day == b.day { return "\(start)–\(pad2(b.hour)):\(pad2(b.minute))" }
        return "\(start) – \(dateTime(endMs, nowMs: nowMs, strings, utcOffsetMinutes: utcOffsetMinutes))"
    }

    /// The countdown to `atMs`: mm:ss under an hour (each second), hours and minutes under a day, days and hours
    /// beyond (each minute), and the deadline-passed text once it is reached.
    static func countdown(atMs: Int64, nowMs: Int64, _ strings: FlareStrings, untilStart: Bool = false) -> PluginCountdown {
        let template = untilStart ? strings.pluginViewStartsIn : strings.pluginViewRemaining
        let r = atMs - nowMs
        if r <= 0 { return PluginCountdown(text: strings.pluginViewDeadlinePassed, refreshMs: nil) }
        func unit(_ template: String, _ n: Int64) -> String { template.replacingOccurrences(of: "{n}", with: String(n)) }
        let time: String
        if r < 3_600_000 {
            let s = Int(r / 1000)
            time = "\(pad2(s / 60)):\(pad2(s % 60))"
            return PluginCountdown(text: template.replacingOccurrences(of: "{time}", with: time),
                                   refreshMs: 1000)
        }
        if r < 86_400_000 {
            let h = r / 3_600_000
            let m = (r % 3_600_000) / 60_000
            time = unit(strings.myInviteUnitHours, h) + (m > 0 ? " " + unit(strings.myInviteUnitMinutes, m) : "")
        } else {
            let d = r / 86_400_000
            let h = (r % 86_400_000) / 3_600_000
            time = unit(strings.myInviteUnitDays, d) + (h > 0 ? " " + unit(strings.myInviteUnitHours, h) : "")
        }
        return PluginCountdown(text: template.replacingOccurrences(of: "{time}", with: time),
                               refreshMs: 60_000)
    }

    /// How long until the countdown's text changes: the next whole second (under an hour) or minute, so the text
    /// turns over on the boundary; nil once it has passed.
    static func countdownDelay(atMs: Int64, nowMs: Int64) -> Int64? {
        let (r, overflow) = atMs.subtractingReportingOverflow(nowMs)
        guard !overflow || atMs > nowMs else { return nil }
        if overflow { return 60_000 }
        guard r > 0 else { return nil }
        let step: Int64 = r < 3_600_000 ? 1000 : 60_000
        return r % step + 1
    }

    // MARK: Rows

    /// The rows to draw (spec rules.pageRows): in order, each key once, the first kept.
    static func rowsOnce(_ rows: [PluginRow]) -> [PluginRow] {
        var seen = Set<String>()
        return rows.filter { seen.insert($0.key).inserted }
    }

    /// A row item's two lines: the first cell, then the other cells in column order (a time column's instant as the
    /// time blocks write it, blank cells skipped) joined with " · ", or nil when none is left.
    static func rowLines(_ block: PluginRowsBlock, _ row: PluginRow, nowMs: Int64, _ strings: FlareStrings,
                         utcOffsetMinutes: Int?) -> PluginRowLines {
        let texts = block.columns.indices.map { index -> String in
            guard row.cells.indices.contains(index) else { return "" }
            let cell = row.cells[index]
            // A status cell draws as its Tag (R3), not in the lines.
            if index > 0, cell.tone != nil || cell.unmapped { return "" }
            if block.columns[index].format == .time, let at = cell.timeMs {
                return dateTime(at, nowMs: nowMs, strings, utcOffsetMinutes: utcOffsetMinutes)
            }
            return PluginFormatRules.text(cell.text, cell.format, strings)
        }
        let rest = texts.dropFirst().filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return PluginRowLines(primary: texts.first ?? "", secondary: rest.isEmpty ? nil : rest.joined(separator: " · "))
    }

    /// A labelled receipt keeps column meanings and the existing time formatter; values remain opaque strings.
    static func rowFields(_ block: PluginRowsBlock, _ row: PluginRow, nowMs: Int64, _ strings: FlareStrings,
                          utcOffsetMinutes: Int?) -> [PluginViewField] {
        block.columns.enumerated().dropFirst().compactMap { index, column in
            guard row.cells.indices.contains(index) else { return nil }
            let cell = row.cells[index]
            let value = column.format == .time && cell.timeMs != nil
                ? dateTime(cell.timeMs!, nowMs: nowMs, strings, utcOffsetMinutes: utcOffsetMinutes)
                : PluginFormatRules.text(cell.text, cell.format, strings)
            return value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : PluginViewField(label: column.label, value: value)
        }
    }

    /// A row whose person cells read as the person's name (spec rules.rowsIcon): the host's, else the fallback name;
    /// never the user id.
    static func namedRow(_ row: PluginRow, resolved: [String: PluginUser]) -> PluginRow {
        guard row.cells.contains(where: { if case .person? = $0.format { return true }; return false }) else { return row }
        let cells = row.cells.map { cell -> PluginRowCell in
            guard case .person(let id)? = cell.format else { return cell }
            return PluginRowCell(text: user(id, resolved: resolved).name, timeMs: cell.timeMs, format: cell.format,
                                 tone: cell.tone, unmapped: cell.unmapped)
        }
        return PluginRow(key: row.key, cells: cells, actions: row.actions, badge: row.badge)
    }

    /// A record row (5.8, spec rules.rowsIcon): the first cell is the value, toned or unmapped cells its Tags (a
    /// completed — success — status stays quiet), the second cell the title, the others (blank ones skipped, time cells
    /// as the time blocks write them) the line under it.
    static func recordLine(_ block: PluginRowsBlock, _ row: PluginRow, nowMs: Int64, _ strings: FlareStrings,
                           utcOffsetMinutes: Int?) -> PluginRecordLine {
        let tagged = Set(row.cells.indices.filter { $0 > 0 && (row.cells[$0].tone != nil || row.cells[$0].unmapped) })
        let rest = tagged.union([0])
        let keep = block.columns.indices.filter { !rest.contains($0) }
        let lines = rowLines(PluginRowsBlock(columns: keep.map { block.columns[$0] }, rows: []),
                             PluginRow(key: row.key, cells: keep.compactMap { row.cells.indices.contains($0) ? row.cells[$0] : nil }),
                             nowMs: nowMs, strings, utcOffsetMinutes: utcOffsetMinutes)
        let value = row.cells.first.map { PluginFormatRules.text($0.text, $0.format, strings) } ?? ""
        let tags = tagged.sorted().map { row.cells[$0] }.filter { $0.unmapped || $0.tone != .success }
        return PluginRecordLine(title: lines.primary, line: lines.secondary, value: value, tags: tags)
    }

    /// A record's value as drawn (R10): a leading hyphen is the minus sign, U+2212.
    static func signedValue(_ value: String) -> String {
        guard let first = value.firstIndex(where: { !$0.isWhitespace }), value[first] == "-" else { return value }
        return value.replacingCharacters(in: first...first, with: "\u{2212}")
    }

    /// The record's leading glyph: the block's icon when the kit knows it, else the ledger's by the value's sign.
    static func recordIcon(_ icon: String?, value: String) -> String {
        if let icon, flareIconNames.contains(icon) { return icon }
        let text = value.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("+") { return "arrow-down" }
        if text.hasPrefix("-") || text.hasPrefix("\u{2212}") { return "send" }
        return "refresh"
    }

    /// The keys of a row: the block actions it offers, in the row's order, each with the input the view bound for it.
    static func rowKeys(_ block: PluginRowsBlock, _ row: PluginRow) -> [PluginRowKey] {
        row.actions.compactMap { offered in
            block.actions.first { $0.id == offered.id }.map { PluginRowKey(action: $0, input: offered.input) }
        }
    }

    /// R2.3 (spec rules.rowTap): a row's only key when it opens a page without a form and is not danger — the whole
    /// row is then that key (no key drawn, a chevron at the end); nil keeps the row's keys.
    static func rowTap(_ block: PluginRowsBlock, _ row: PluginRow) -> PluginRowKey? {
        let keys = rowKeys(block, row)
        guard keys.count == 1, let key = keys.first, key.action.target?.kind == "page",
              (key.action.form ?? []).isEmpty, key.action.style != .danger else { return nil }
        return key
    }
}

/// A record row's words (5.8): the title and the line under it, the value at the end and its Tags.
struct PluginRecordLine: Equatable, Sendable {
    let title: String
    let line: String?
    let value: String
    let tags: [PluginRowCell]
}

/// A row item's lines: the first cell, and the other cells joined (nil when none is left).
struct PluginRowLines: Equatable, Sendable {
    let primary: String
    let secondary: String?
}

/// A key at a row's end: the block action and the input bound for that row.
struct PluginRowKey: Equatable, Sendable {
    let action: PluginViewAction
    let input: [String: PluginJSONValue]
}

// MARK: - Running an action

/// What running an action asks for next: the kit DangerConfirm with its text, the form of those inputs, or nothing
/// more (the action goes out).
enum PluginActionStep: Equatable, Sendable {
    case confirm(String)
    case form([String])
    case emit
}

/// One way for every action on a view — a key, a menu item, a choices submit, a row key: confirm first, then the
/// form, then out.
enum PluginActionFlow {
    static func start(_ action: PluginViewAction) -> PluginActionStep {
        if let confirm = action.confirm, !confirm.isEmpty { return .confirm(confirm) }
        return confirmed(action)
    }

    /// The confirmation was accepted (or there was none): the form, or out.
    static func confirmed(_ action: PluginViewAction) -> PluginActionStep {
        if let form = action.form, !form.isEmpty { return .form(form) }
        return .emit
    }

    /// What goes out: the action's payload, with the form's values when a form collected them.
    static func payload(_ payload: PluginActionPayload, formValues: [String: PluginJSONValue]?) -> PluginActionPayload {
        var out = payload
        if let formValues { out.formValues = formValues }
        return out
    }
}

// MARK: - Plugin pages

/// One select filter of a page (spec rules.pageFilters): its input, the tabs (all, then the input's choices) and the
/// value the host's filters select (nil: all).
struct PluginPageFilter: Equatable, Identifiable, Sendable {
    struct Tab: Equatable, Sendable {
        /// nil is all.
        let value: String?
        let label: String
    }

    let input: PluginInput
    let tabs: [Tab]
    let selected: String?
    var id: String { input.id }
}

enum PluginPageRules {
    /// A page with a rows block shows the select inputs among its filter inputs, in input order; each starts with all.
    /// The selected tab is the host's value when it is one of the choices, else all.
    static func filters(_ view: PluginViewModel, values: [String: PluginJSONValue], all: String) -> [PluginPageFilter] {
        guard view.rowsBlock != nil else { return [] }
        return PluginViewFormat.filterInputs(view).compactMap { input in
            guard input.kind == .select, let choices = input.choices, !choices.isEmpty else { return nil }
            let value = values[input.id]?.stringValue
            let selected = choices.contains { $0.value == value } ? value : nil
            return PluginPageFilter(input: input,
                                    tabs: [.init(value: nil, label: all)] + choices.map { .init(value: $0.value, label: $0.label) },
                                    selected: selected)
        }
    }

    /// The host's filters after choosing `value` (nil: all) on `filter`: that input set, or removed for all; nil when
    /// the chosen tab is already the selected one (nothing to ask for).
    /// 5.8: "清除筛选" — every filter of `filters` back to all; nil when none is set.
    static func cleared(_ filters: [PluginPageFilter], in values: [String: PluginJSONValue]) -> [String: PluginJSONValue]? {
        guard filters.contains(where: { $0.selected != nil }) else { return nil }
        let ids = Set(filters.map(\.input.id))
        return values.filter { !ids.contains($0.key) }
    }

    static func choose(_ filter: PluginPageFilter, value: String?,
                       in values: [String: PluginJSONValue]) -> [String: PluginJSONValue]? {
        guard value != filter.selected else { return nil }
        var next = values
        if let value { next[filter.input.id] = .string(value) } else { next[filter.input.id] = nil }
        return next
    }

    /// An unavailable page's words: the reason's copy, or the empty text when it names none.
    static func unavailableText(_ view: PluginViewModel, _ strings: FlareStrings) -> String {
        view.unavailableReason.map { PluginViewFormat.reasonText($0, strings) } ?? strings.pluginViewEmpty
    }

    /// Only an unreachable catalog is worth asking again.
    static func unavailableRetry(_ view: PluginViewModel) -> Bool { view.unavailableReason == .catalogUnreachable }

    /// The tabs a page draws (§4.7, spec rules.pageTabs): an available view's, when it has 2 or more; without a view,
    /// the `last` ones drawn with `page` selected when it is one of them; else none.
    static func tabs(view: PluginPageViewModel?, page: String, last: [PluginPageTab]) -> [PluginPageTab] {
        if let view { return view.view.available && view.tabs.count >= 2 ? view.tabs : [] }
        guard last.contains(where: { $0.page == page }) else { return [] }
        return last.map { PluginPageTab(page: $0.page, label: $0.label, selected: $0.page == page) }
    }

    /// The page a chosen segment opens: an unselected tab's; the selected one opens nothing.
    static func tabChoice(_ tabs: [PluginPageTab], index: Int) -> String? {
        guard tabs.indices.contains(index), !tabs[index].selected else { return nil }
        return tabs[index].page
    }
}

// MARK: - Settling

/// What the host reports about the card's actions, observed as one value so every field of a change is read
/// together: a host may set the error, clear `busyActionId` and move `settleToken` in a single update.
struct PluginHostSignal: Equatable, Sendable {
    var busy = false
    var busyActionId: String?
    var error: String?
    var formErrors: [PluginFormError] = []
    var settleToken = 0

    static func failed(error: String?, formErrors: [PluginFormError]) -> Bool {
        !(error ?? "").isEmpty || !formErrors.isEmpty
    }

    /// The result reports a failure: an error or form errors.
    var failed: Bool { Self.failed(error: error, formErrors: formErrors) }
}

/// What a host change does to an open form the user submitted: nothing yet, close it (a clean result) or keep it
/// open with the error or the form errors.
enum PluginFormSettle: Equatable, Sendable { case wait, close, keep }

/// Local synchronous lock while an inline submit waits for the same host completion signals as a sheet form.
struct PluginInlineFormState {
    private(set) var pending = false
    private(set) var submitted = false
    private(set) var revision = 0
    mutating func begin(_ actionId: String) -> Bool {
        guard !pending else { return false }
        pending = true; submitted = true
        return true
    }
    mutating func settle(from old: PluginHostSignal, to new: PluginHostSignal, actionId: String) {
        guard pending else { return }
        switch PluginSettleRules.form(from: old, to: new, actionId: actionId) {
        case .wait: break
        case .keep: pending = false
        case .close: pending = false; submitted = false; revision += 1
        }
    }
}

enum PluginSettleRules {
    /// The form of `actionId` settles when `settleToken` moves, or (the fallback) when the card or that action stops
    /// being busy.
    static func form(from old: PluginHostSignal, to new: PluginHostSignal, actionId: String) -> PluginFormSettle {
        let wasPending = old.busy || old.busyActionId == actionId
        let pending = new.busy || new.busyActionId == actionId
        guard new.settleToken != old.settleToken || (wasPending && !pending) else { return .wait }
        return new.failed ? .keep : .close
    }
}

extension PluginTimeBlock {
    var rangeEnd: Int64? { countdown && (endMs ?? atMs) > atMs ? endMs : nil }

    func countdown(at now: Int64, strings: FlareStrings) -> PluginCountdown? {
        guard countdown else { return nil }
        guard let end = rangeEnd else { return PluginViewFormat.countdown(atMs: atMs, nowMs: now, strings) }
        if now >= end { return PluginCountdown(text: strings.pluginViewEnded, refreshMs: nil) }
        if now >= atMs { return PluginCountdown(text: strings.pluginViewStepCurrent, refreshMs: Int(end - now)) }
        return PluginViewFormat.countdown(atMs: atMs, nowMs: now, strings, untilStart: true)
    }
}

extension PluginViewModel {
    func replyEnded(at now: Int64) -> Bool {
        blocks.contains { block in
            guard case .time(let time) = block, let end = time.rangeEnd else { return false }
            return now >= end
        }
    }
}
