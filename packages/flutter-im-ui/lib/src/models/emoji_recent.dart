/// The most recent emoji keys the panel keeps (spec/emoji-recent-vectors.json).
const flareEmojiRecentMax = 8;

/// The stored recent list after inserting [key]: [key] first, its older copy
/// removed, at most [flareEmojiRecentMax] keys.
List<String> flareRecordEmojiUse(List<String> recent, String key) => [
  key,
  ...recent.where((entry) => entry != key),
].take(flareEmojiRecentMax).toList();

/// The recent keys the current resource set still has, in stored order.
List<String> flareVisibleRecentEmoji(
  List<String> recent,
  Iterable<String> available,
) {
  final known = available.toSet();
  return [
    for (final key in recent)
      if (known.contains(key)) key,
  ];
}
