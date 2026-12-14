import SwiftUI

/// Optional global page behavior for SearchPanelView. A local panel has no
/// directory action. A lookup requires activating the dedicated last row.
public struct FlareGlobalSearchPage {
    let layout: FlareGlobalSearchLayout
    let position: FlareSearchPosition
    let directory: FlareSearchSnapshot?
    let onLookup: (String) -> Void
    let conversations: [ConversationRowData]
    let onRecent: (String) -> Void
    let onAddFriend: () -> Void
    /// A missing destination removes the shortcut from both the list and keyboard navigation.
    let onServices: (() -> Void)?
    let onEdit: () -> Void

    public init(layout: FlareGlobalSearchLayout, position: FlareSearchPosition = FlareSearchPosition(),
                directory: FlareSearchSnapshot? = nil,
                onLookup: @escaping (String) -> Void,
                conversations: [ConversationRowData],
                onRecent: @escaping (String) -> Void,
                onAddFriend: @escaping () -> Void, onServices: (() -> Void)?,
                onEdit: @escaping () -> Void) {
        self.layout = layout
        self.position = position
        self.directory = directory
        self.onLookup = onLookup
        let ids = layout.sections.first { $0.kind == .recentConversations }?.ids ?? []
        self.conversations = ids.compactMap { id in conversations.first { $0.id == id } }
        self.onRecent = onRecent
        self.onAddFriend = onAddFriend
        self.onServices = onServices
        self.onEdit = onEdit
    }
}

/// Keep only a scroll offset and selected row in memory, scoped to one
/// search presentation. Keep it when opening a chat, discard on explicit cancel.
public final class FlareSearchPosition {
    let space = UUID()
    var selection: SearchRow?
    var offset: CGFloat = .zero

    public init() {}

    func reset() {
        selection = nil
        offset = .zero
    }

    /// Align matching fractions of the scroll view and the whole result stack.
    func anchor(content: CGFloat, viewport: CGFloat) -> UnitPoint {
        guard content > viewport else { return .top }
        return UnitPoint(x: UnitPoint.top.x, y: min(1, max(0, offset / (content - viewport))))
    }
}

/// Include the kind because a contact and a group can share an ID.
enum SearchRow: Hashable {
    case recent(String)
    case addFriend
    case services
    case hit(SearchResultKind, String)
    case lookup

    static func rows(recent: [String], quickAccess: Bool, services: Bool,
                     groups: [SearchResultGroup], lookup: Bool) -> [SearchRow] {
        if quickAccess { return recent.map(SearchRow.recent) + (services ? [.addFriend, .services] : [.addFriend]) }
        var rows: [SearchRow] = []
        for group in groups {
            rows.append(contentsOf: group.items.map { .hit($0.kind, $0.id) })
        }
        if lookup { rows.append(.lookup) }
        return rows
    }

    static func move(_ direction: Int, from current: SearchRow?, in rows: [SearchRow]) -> SearchRow? {
        guard let current, let index = rows.firstIndex(of: current) else {
            return direction < 0 ? rows.last : rows.first
        }
        if direction < 0 { return index == rows.startIndex ? rows.last : rows[rows.index(before: index)] }
        let next = rows.index(after: index)
        return next == rows.endIndex ? rows.first : rows[next]
    }

    /// Narrow layouts have no implicit selection. In the palette, never make
    /// an online lookup the implicit Return target.
    static func selected(_ current: SearchRow?, in rows: [SearchRow], palette: Bool) -> SearchRow? {
        if let current, rows.contains(current) { return current }
        return palette && rows.first != .lookup ? rows.first : nil
    }

    /// A bare Return can only open a local hit.
    static func target(_ current: SearchRow?, in rows: [SearchRow]) -> SearchRow? {
        if let current { return rows.contains(current) ? current : nil }
        if case .hit? = rows.first { return rows.first }
        return nil
    }
}


struct SearchResultPresentation {
    var palette = false
    var conversationSearch = false
    var selection: SearchRow?
    var hover: ((SearchRow) -> Void)?
}

private struct SearchPresentationKey: EnvironmentKey {
    static let defaultValue = SearchResultPresentation()
}

extension EnvironmentValues {
    var searchPresentation: SearchResultPresentation {
        get { self[SearchPresentationKey.self] }
        set { self[SearchPresentationKey.self] = newValue }
    }
}
