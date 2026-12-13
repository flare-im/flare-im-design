import Foundation

/// Maximum number of recent resource keys per app and account (spec/emoji-recent-vectors.json).
public let flareEmojiRecentMax = 8

/// The stored recent list after inserting `key`: `key` first, its older copy
/// removed, at most `flareEmojiRecentMax` keys.
public func flareRecordEmojiUse(_ recent: [String], key: String) -> [String] {
    Array(([key] + recent.filter { $0 != key }).prefix(flareEmojiRecentMax))
}

/// Intersect the panel's opening snapshot with the current resources, preserving stored order.
public func flareVisibleRecentEmoji(_ recent: [String], available: some Sequence<String>) -> [String] {
    let known = Set(available)
    return recent.filter(known.contains)
}
