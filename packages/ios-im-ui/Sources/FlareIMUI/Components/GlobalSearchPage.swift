import SwiftUI

/// Optional global page behavior for SearchPanelView. A local panel has no
/// directory action. A lookup requires activating the dedicated last row.
public struct FlareGlobalSearchPage {
    let layout: FlareGlobalSearchLayout
    let position: FlareSearchPosition
    let onLookup: (String) -> Void
    let onClearRecent: () -> Void
    let onEdit: () -> Void

    public init(layout: FlareGlobalSearchLayout, position: FlareSearchPosition = FlareSearchPosition(),
                onLookup: @escaping (String) -> Void,
                onClearRecent: @escaping () -> Void, onEdit: @escaping () -> Void) {
        self.layout = layout
        self.position = position
        self.onLookup = onLookup
        self.onClearRecent = onClearRecent
        self.onEdit = onEdit
    }
}

/// Keep only a scroll offset and selected row in memory, scoped to one
/// search presentation. Discard this object when dismissing the search.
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
    case hit(SearchResultKind, String)
    case lookup

    static func rows(recent: [String], groups: [SearchResultGroup], lookup: Bool) -> [SearchRow] {
        var rows = recent.map(SearchRow.recent)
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

    /// A bare Return can open the first local hit, but must never send the
    /// query off this device or run a previous search without selection.
    static func target(_ current: SearchRow?, in rows: [SearchRow]) -> SearchRow? {
        if let current { return rows.contains(current) ? current : nil }
        if case .hit? = rows.first { return rows.first }
        return nil
    }
}

struct SearchSelectionKey: EnvironmentKey {
    static let defaultValue: SearchRow? = nil
}

extension EnvironmentValues {
    var searchSelection: SearchRow? {
        get { self[SearchSelectionKey.self] }
        set { self[SearchSelectionKey.self] = newValue }
    }
}

extension View {
    func searchRow(_ id: SearchRow, selection: SearchRow?, colors: FlareColors) -> some View {
        self.background(RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
            .fill(selection == id ? colors.bgSelected : .clear))
            .accessibilityAddTraits(selection == id ? .isSelected : [])
            .id(id)
    }
}
