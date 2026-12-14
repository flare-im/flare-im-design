import SwiftUI

/// Key navigation follows the same grid as touch. Unavailable tiles occupy
/// their normal slots, so a disabled item never shifts the next row's columns.
struct ComposerPanelKeyboard: Equatable {
    enum Key: CaseIterable, Hashable {
        case left, right, up, down, enter

        var equivalent: KeyEquivalent {
            switch self {
            case .left: return .leftArrow
            case .right: return .rightArrow
            case .up: return .upArrow
            case .down: return .downArrow
            case .enter: return .return
            }
        }
    }

    enum Command: Equatable {
        case focus(String, page: Int)
        case select(String)
    }

    private let slots: [String?]
    private let columns: Int
    private let pageSize: Int
    private let paged: Bool

    init(actions: [FlareComposerAction], columns: Int, rowsPerPage: Int?) {
        slots = actions.map { $0.enabled && $0.visible ? $0.id : nil }
        self.columns = max(1, columns)
        paged = rowsPerPage != nil
        pageSize = rowsPerPage.map { max(1, $0) * max(1, columns) } ?? max(1, actions.count)
    }

    func clampedPage(_ page: Int) -> Int {
        composerPanelPage(page, pages: (slots.count + pageSize - 1) / pageSize)
    }

    /// Swiping a page or receiving a new menu must never leave Return bound
    /// to a disabled tile or a button hidden on another page.
    func current(on page: Int, keeping active: String?) -> String? {
        let visible = slots.dropFirst(clampedPage(page) * pageSize).prefix(pageSize)
        if let active, visible.contains(active) { return active }
        return visible.compactMap { $0 }.first
    }

    /// Horizontal movement follows reading order across rows and pages.
    /// Vertical movement stays in the same column, including on a short row.
    func command(_ key: Key, active: String?, page: Int) -> Command? {
        let current = current(on: page, keeping: active)
        if paged, active == nil, let current {
            return key == .enter ? nil : .focus(current, page: clampedPage(page))
        }
        let delta: Int
        switch key {
        case .up: delta = -columns
        case .down: delta = columns
        case .left: delta = -1
        case .right: delta = 1
        case .enter:
            guard let current, active == nil || current == active else { return nil }
            return .select(current)
        }
        let start = clampedPage(page) * pageSize
        let index = current.flatMap { slots.firstIndex(of: $0) }
        // All-loading pages should still allow returning to the previous page.
        let step = index == nil ? delta.signum() : delta
        var next = (index ?? (delta < 0 ? start : start + pageSize - 1)) + step
        while slots.indices.contains(next) {
            if let id = slots[next] { return .focus(id, page: next / pageSize) }
            next += step
        }
        return nil
    }
}
