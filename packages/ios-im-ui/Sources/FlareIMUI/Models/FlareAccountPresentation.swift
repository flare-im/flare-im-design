import SwiftUI

/// A host-selected visual contract, independent of plugin IDs and money rules.
public enum FlarePluginPageAppearance: Sendable { case document, account }

enum FlareAccountLayout: String { case wallet, flow, ledger }

/// 5.8: what a ledger amount's sign tells — money in (+), money out (- or −); nothing else is guessed.
enum FlareLedgerKind: Equatable { case income, spend, other }

struct FlareAccountFlowResult {
    let text: String
    let tone: FlareStatusTone
    init?(_ view: PluginViewModel) {
        let props = view.presentation?.props
        let lines = [props?["resultTitle"]?.stringValue, props?["resultDescription"]?.stringValue]
            .compactMap { $0 }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if !lines.isEmpty {
            text = lines.joined(separator: "\n")
            tone = props?["resultTone"]?.stringValue.flatMap(FlareStatusTone.init(rawValue:)) ?? .neutral
        } else {
            let account = FlareAccountPresentation(view)
            guard account.layout == .flow, account.primary.isEmpty,
                  PluginView.inlineHeading(props?["formTitle"]?.stringValue) != nil,
                  !view.blocks.contains(where: { block in
                      guard case .status(let status) = block else { return false }
                      return PluginView.inlineHeading(status.text) != nil && (status.tone == .warning || status.tone == .danger)
                  }),
                  let description = PluginView.inlineHeading(props?["formUnavailableDescription"]?.stringValue) else { return nil }
            text = description
            tone = .neutral
        }
    }
}

/// Presentation slots order already-visible actions; they cannot grant a capability or invent an action.
struct FlareAccountPresentation {
    static let revealBalanceAction = "revealBalance"

    static func actions(in view: PluginViewModel) -> [PluginViewAction] {
        guard view.available, !view.readOnly else { return [] }
        return (view.actions + view.menuActions).filter { $0.id != revealBalanceAction }
    }

    let layout: FlareAccountLayout
    let primary: [PluginViewAction]
    let shortcuts: [PluginViewAction]
    let services: [PluginViewAction]
    let groupByDate: Bool
    init(_ view: PluginViewModel) {
        layout = FlareAccountLayout(rawValue: view.presentation?.props["layout"]?.stringValue ?? "") ?? .ledger
        groupByDate = view.presentation?.props["groupByDate"]?.boolValue ?? (layout != .wallet)
        let available = Self.actions(in: view)
        let slots = layout == .flow ? ["submit"] : ["primary", "secondary", "tertiary"]
        var seen = Set<String>()
        let declared = slots.compactMap { slot -> PluginViewAction? in
            guard let id = view.presentation?.actions[slot], seen.insert(id).inserted else { return nil }
            return available.first { $0.id == id }
        }
        let preferred = declared + (layout == .flow ? available.filter { $0.style == .primary && seen.insert($0.id).inserted } : [])
        primary = preferred
        var shortcutSeen = Set(preferred.map(\.id))
        let quick = layout == .wallet ? ["shortcutPrimary", "shortcutSecondary", "shortcutTertiary"].compactMap { slot -> PluginViewAction? in
            guard let id = view.presentation?.actions[slot], shortcutSeen.insert(id).inserted else { return nil }
            return available.first { $0.id == id }
        } : []
        shortcuts = quick
        services = available.filter { action in !preferred.contains { $0.id == action.id } && !quick.contains { $0.id == action.id } }
    }
}

/// R12: a structurally derived account (no presentation; a section holding a maskable amount hero without actions,
/// and exactly one rows block of at least two columns) as the account renderer reads it — the twin of Vue
/// `flareAccountDocument` and Compose `pluginAccountDocument`: the hero and the stats lead the fields, the section's
/// other blocks come first, and a `wallet` presentation names the first two primary page actions. Any other view
/// comes back as it is.
func flareAccountDocument(_ view: PluginViewModel) -> PluginViewModel {
    guard view.presentation == nil else { return view }
    var found: (section: PluginSectionBlock, hero: Int)?
    for block in view.blocks where found == nil {
        guard case .section(let section) = block else { continue }
        if let hero = section.blocks.firstIndex(where: { if case .hero(let h) = $0 { return h.amount && h.maskable }; return false }) {
            found = (section, hero)
        }
    }
    guard let found, case .hero(let hero) = found.section.blocks[found.hero], hero.actions.isEmpty else { return view }
    let head = found.section, heroIndex = found.hero
    let rows = view.blocks.compactMap { block -> PluginRowsBlock? in if case .rows(let rows) = block { return rows }; return nil }
    guard rows.count == 1, rows[0].columns.count >= 2 else { return view }
    let page = { (action: PluginViewAction) in
        action.target?.kind == "page" && action.confirm?.isEmpty != false && action.form?.isEmpty != false
    }
    let stats = head.blocks.flatMap { block -> [PluginViewField] in
        guard case .stats(let stats) = block else { return [] }
        return stats.items.map { PluginViewField(label: $0.label, value: $0.value, format: $0.format) }
    }
    var props: [String: PluginJSONValue] = ["layout": "wallet", "summaryTitle": .string(head.label.flatMap { $0.isEmpty ? nil : $0 } ?? view.title)]
    if rows[0].actions.count == 1, page(rows[0].actions[0]) { props["rowEntryAction"] = .string(rows[0].actions[0].id) }
    var slots: [String: String] = [:]
    for (index, action) in view.actions.filter({ $0.style == .primary && page($0) }).prefix(2).enumerated() {
        slots[index == 0 ? "primary" : "secondary"] = action.id
    }
    let rest = head.blocks.enumerated().compactMap { index, block -> PluginBlock? in
        if index == heroIndex { return nil }
        if case .stats = block { return nil }
        return block
    }
    return PluginViewModel(available: view.available, title: view.title,
                           fields: [PluginViewField(label: hero.label ?? "", value: hero.value, format: hero.format)] + stats + view.fields,
                           actions: view.actions, blocks: rest + view.blocks.filter { $0 != .section(head) },
                           inputs: view.inputs, detail: view.detail, nextCursor: view.nextCursor, menuActions: view.menuActions,
                           unavailableReason: view.unavailableReason,
                           presentation: PluginPresentation(renderer: "account", props: props, actions: slots), minBuild: view.minBuild)
}

struct FlareAccountEntry: Identifiable {
    let id: String
    let block: PluginRowsBlock
    let row: PluginRow
    var separateBadge = false
    /// R10: a money cell with its currency through the payment amount formatter; a signed ledger text as sent.
    var amount: String { row.cells.first.map { PluginFormatRules.money($0.text, $0.format) } ?? "" }
    var title: String { (!separateBadge ? row.badge?.text : nil) ?? (row.cells.count > 1 ? row.cells[1].text : block.columns.first?.label ?? "") }
    /// R3: the title is a value outside its declared values: the kit writes the unknown status instead.
    var titleUnmapped: Bool {
        if !separateBadge, let badge = row.badge { return badge.unmapped }
        return row.cells.count > 1 && row.cells[1].unmapped
    }
    var walletTitle: String { row.cells.count > 1 ? row.cells[1].text : "" }
    var walletCaption: String { block.columns.first?.label ?? "" }
    var walletFields: [PluginViewField] {
        row.cells.enumerated().dropFirst(2).compactMap { index, cell in
            guard !cell.text.isEmpty, block.columns.indices.contains(index) else { return nil }
            return PluginViewField(label: block.columns[index].label, value: cell.text, tone: cell.tone, unmapped: cell.unmapped)
        }
    }
    /// The words under the title; a status (a toned cell) draws as a Tag instead (``statuses``).
    var subtitle: String {
        row.cells.enumerated().compactMap { index, cell in
            guard index >= (separateBadge || row.badge == nil ? 2 : 1), index < 3,
                  block.columns.indices.contains(index), block.columns[index].format != .time,
                  !cell.text.isEmpty, cell.tone == nil, !cell.unmapped else { return nil }
            return cell.text
        }.joined(separator: " · ")
    }
    /// 5.8: the Tags under the amount — the separate badge and the toned cells after the amount (R3) — a completed
    /// (success) one left out.
    var statuses: [PluginBadge] {
        let badge = separateBadge ? row.badge.map { [$0] } ?? [] : []
        let cells = row.cells.dropFirst().filter { $0.tone != nil || $0.unmapped }
            .map { PluginBadge(text: $0.text, tone: $0.tone ?? .neutral, unmapped: $0.unmapped) }
        return (badge + cells).filter { $0.unmapped || $0.tone != .success }
    }
    var timeMs: Int64? {
        for (index, column) in block.columns.enumerated() where column.format == .time {
            if row.cells.indices.contains(index) { return row.cells[index].timeMs }
        }
        return nil
    }
    static func entries(_ view: PluginViewModel) -> [Self] {
        view.blocks.enumerated().flatMap { index, block -> [Self] in
            guard case .rows(let rows) = block else { return [] }
            return PluginViewFormat.rowsOnce(rows.rows).map { Self(id: "\(index)/\($0.key)", block: rows, row: $0, separateBadge: view.presentation?.props["rowBadgePlacement"]?.stringValue == "separate") }
        }
    }
}

func flareAccountUrgentBlocks(_ view: PluginViewModel) -> [PluginBlock] {
    let layout = view.presentation?.props["layout"]?.stringValue
    guard layout == "wallet" || layout == "ledger" else {
        return view.blocks.filter { block in
            switch block {
            case .note(let note): return note.tone == .warning || note.tone == .danger
            case .banner(let banner): return !banner.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            default: return false
            }
        }
    }
    return view.blocks.filter { block in
        switch block {
        case .note(let note): return !note.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (note.tone == .warning || note.tone == .danger)
        case .status(let status): return !status.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (status.tone == .warning || status.tone == .danger)
        // 5.1: a banner (the wallet's unconfirmed operation, with its own review key) leads the page.
        case .banner(let banner): return !banner.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: return false
        }
    }
}

extension FlareAccountView {
    static func entryAction(_ view: PluginViewModel, entry: FlareAccountEntry, busy: Bool, handled: Bool) -> PluginRowKey? {
        guard view.available, !view.readOnly, !busy, handled,
              let id = view.presentation?.props["rowEntryAction"]?.stringValue else { return nil }
        return PluginViewFormat.rowKeys(entry.block, entry.row).first { $0.action.id == id && $0.action.confirm?.isEmpty != false && $0.action.form?.isEmpty != false }
    }
    /// An action the account view's own keys run in one tap: no confirmation, no form, no native capture. Every other
    /// one goes through ``PluginView`` so its guards stay.
    static func direct(_ action: PluginViewAction) -> Bool {
        action.confirm?.isEmpty != false && action.form?.isEmpty != false && action.target?.kind != "native"
    }
    /// 5.2: with no account the page's key is the action that opens one — the first primary action that collects a
    /// form (`create`: an operation with a form); the page links beside it are not it.
    static func setupAction(_ actions: [PluginViewAction]) -> PluginViewAction? {
        actions.first { $0.style == .primary && !($0.form ?? []).isEmpty }
    }
    /// 5.2: the opening requests' key under it — the page destination declared next to the opening action (before it,
    /// else after). No words are read: the first page link of the list would be another destination (收款方式).
    static func setupProgress(_ actions: [PluginViewAction], create: PluginViewAction) -> PluginViewAction? {
        guard let at = actions.firstIndex(where: { $0.id == create.id }) else { return nil }
        return [at - 1, at + 1].filter(actions.indices.contains).map { actions[$0] }
            .first { PluginExperienceRules.role($0) == .destination && direct($0) }
    }
    static func ledgerKind(_ amount: String) -> FlareLedgerKind {
        switch amount.first(where: { !$0.isWhitespace }) {
        case "+": return .income
        case "-", "\u{2212}": return .spend
        default: return .other
        }
    }
    /// R10: money out reads with the minus sign (U+2212), never a hyphen.
    static func signedAmount(_ amount: String) -> String {
        guard let index = amount.firstIndex(where: { !$0.isWhitespace }), amount[index] == "-" else { return amount }
        return amount.replacingCharacters(in: index...index, with: "\u{2212}")
    }
}
