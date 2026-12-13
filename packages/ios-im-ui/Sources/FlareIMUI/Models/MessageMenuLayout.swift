import Foundation

/// The action ids in a message's long-press sheet and pointer menu
/// (spec/message-menu-layout-vectors.json).
public struct FlareMessageMenuLayout: Equatable, Sendable {
    /// At most four icon buttons, in order of priority.
    public let quick: [String]
    /// Neutral rows, including host and plugin actions.
    public let list: [String]
    /// Red rows at the bottom of the menu.
    public let danger: [String]
}

private let quickLimit = 4
private let quickPriority = [
    "resend", "reply", "forward", "save", "locate", "copy", "multiSelect", "pin", "unpin",
]
private let listOrder = [
    "edit", "save", "locate", "copy", "multiSelect", "preview", "mark", "pin", "pinSelf", "unpin", "scan", "report",
]
private let dangerIds = ["recall", "deleteSelf", "deleteForMembers"]

/// Lays out only the actions the host allows. Remove each id as it is placed
/// so a repeated id appears once and unknown extras retain their input order.
public func flareLayoutMessageMenu(_ actions: [String]) -> FlareMessageMenuLayout {
    var remaining = Set(actions)
    let quick = Array(quickPriority.filter(remaining.contains).prefix(quickLimit))
    remaining.subtract(quick)
    let danger = dangerIds.filter { remaining.remove($0) != nil }
    let list = (listOrder + actions).filter { remaining.remove($0) != nil }
    return FlareMessageMenuLayout(quick: quick, list: list, danger: danger)
}

/// Resolve the same sections back to the original labels, icons and availability.
struct MessageMenuSections {
    let quick: [FlareMessageMenuEntry]
    let list: [FlareMessageMenuEntry]
    let danger: [FlareMessageMenuEntry]

    init(_ entries: [FlareMessageMenuEntry]) {
        let layout = flareLayoutMessageMenu(entries.map(\.id))
        let byID = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        quick = layout.quick.compactMap { byID[$0] }
        list = layout.list.compactMap { byID[$0] }
        danger = layout.danger.compactMap { byID[$0] }
    }
}
