import Foundation

/// Filter choices and relative ranges shared by the page and the inspector.
/// Make one anchor per opening. A week is seven elapsed days, a month thirty.
public struct FlareConversationSearch {
    public let filters: [String: String]
    public let filterOrder: [String]
    public let ranges: [FlareSearchRangeOption]
    private static let dayMillis: Int64 = 86_400_000
    private static let week = 7 * dayMillis
    private static let month = 30 * dayMillis

    public init(anchor: Date, strings: FlareAppStrings, kit: FlareStrings) {
        let choices = [
            ("all", strings.chatSearchFilterAll), ("text", strings.chatSearchFilterText),
            ("media", strings.chatSearchFilterMedia), ("image", strings.chatSearchFilterImage),
            ("video", strings.chatSearchFilterVideo), ("audio", strings.chatSearchFilterAudio),
            ("file", strings.chatSearchFilterFile)
        ]
        filters = Dictionary(uniqueKeysWithValues: choices)
        filterOrder = choices.map { $0.0 }
        let end = Int64(anchor.timeIntervalSince1970 * 1000)
        ranges = [
            .init(id: "all", label: kit.searchDateRangeFilterUnlimited),
            .init(id: "week", label: strings.chatSearchRangeWeek, fromTime: end - Self.week, toTime: end),
            .init(id: "month", label: strings.chatSearchRangeMonth, fromTime: end - Self.month, toTime: end)
        ]
    }

    /// Keep the previous results until another search, updating just the selected relative bounds.
    public func restoring(_ snapshot: FlareSearchSnapshot) -> FlareSearchSnapshot {
        let previous = snapshot.criteria
        guard let from = previous.fromTime, let to = previous.toTime, from >= .zero, to >= from,
              let range = ranges.first(where: { option in
                  guard let start = option.fromTime, let end = option.toTime else { return false }
                  return end - start == to - from
              }) else { return snapshot }
        let criteria = FlareSearchCriteria(query: previous.query, filterId: previous.filterId,
                                           fromTime: range.fromTime, toTime: range.toTime)
        return .init(criteria: criteria, state: snapshot.state, groups: snapshot.groups,
                     error: snapshot.error, warning: snapshot.warning)
    }
}
