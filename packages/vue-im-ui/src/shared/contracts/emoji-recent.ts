/** The most recent emoji keys the panel keeps (spec/emoji-recent-vectors.json). */
export const FLARE_EMOJI_RECENT_MAX = 8;

/** The stored recent list after inserting `key`: `key` first, its older copy removed, at most eight keys. */
export function flareRecordEmojiUse(recent: readonly string[], key: string): string[] {
  return [key, ...recent.filter((entry) => entry !== key)].slice(0, FLARE_EMOJI_RECENT_MAX);
}

/** The recent keys the current resource set still has, in stored order. */
export function flareVisibleRecentEmoji(recent: readonly string[], available: Iterable<string>): string[] {
  const known = new Set(available);
  return recent.filter((key) => known.has(key));
}
