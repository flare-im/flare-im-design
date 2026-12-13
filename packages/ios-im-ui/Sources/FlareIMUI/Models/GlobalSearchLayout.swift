import Foundation

/// A section of the global search page (spec/global-search-layout-vectors.json).
public enum FlareSearchSectionKind: String, Sendable, CaseIterable {
    case recent, friends, groups, messages, services

    static let resultOrder: [Self] = [.friends, .groups, .messages, .services]
}

public struct FlareSearchSection: Equatable, Sendable {
    public let kind: FlareSearchSectionKind
    public let ids: [String]
}

public struct FlareGlobalSearchLayout: Equatable, Sendable {
    public let sections: [FlareSearchSection]
    /// Only explicit activation of this row can start a directory search.
    public let lookup: Bool
    /// A non-empty query with no local hit: say only this device was searched.
    public let localEmpty: Bool
}

/// The page for `query`: recent queries when it is blank, else the non-empty
/// local kinds of `results` in fixed order and the lookup row.
public func flareLayoutGlobalSearch(
    _ query: String, results: [FlareSearchSectionKind: [String]], recent: [String]
) -> FlareGlobalSearchLayout {
    if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        let sections = recent.isEmpty ? [] : [FlareSearchSection(kind: .recent, ids: recent)]
        return FlareGlobalSearchLayout(sections: sections, lookup: false, localEmpty: false)
    }
    let sections = FlareSearchSectionKind.resultOrder.compactMap { kind in
        results[kind].flatMap { $0.isEmpty ? nil : FlareSearchSection(kind: kind, ids: $0) }
    }
    return FlareGlobalSearchLayout(sections: sections, lookup: true, localEmpty: sections.isEmpty)
}
