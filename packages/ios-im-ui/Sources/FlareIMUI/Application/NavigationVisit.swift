import Foundation

/// The root currently on screen and the surviving visits in least-to-most recent order.
public struct FlareNavigationVisit: Equatable, Sendable {
    public let active: String
    public let visited: [String]
}

/// Keeps a valid selection and drops unavailable roots, including their cached destinations.
/// With no items every root counts as present. See spec/navigation-visit-vectors.json.
public func resolveNavigationVisit(items: [String], active: String, visited: [String]) -> FlareNavigationVisit {
    let available = Set(items)
    let present = { (id: String) in items.isEmpty || available.contains(id) }
    var kept = visited.filter(present)
    let selected = present(active) ? active : kept.last ?? items.first ?? active
    kept.removeAll { $0 == selected }
    kept.append(selected)
    return FlareNavigationVisit(active: selected, visited: kept)
}
