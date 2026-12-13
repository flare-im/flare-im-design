package com.flare.im.ui

/** The most recent emoji keys the panel keeps (spec/emoji-recent-vectors.json). */
const val FLARE_EMOJI_RECENT_MAX = 8

/** The stored recent list after inserting [key]: [key] first, its older copy removed, at most eight keys. */
fun flareRecordEmojiUse(recent: List<String>, key: String): List<String> =
    (listOf(key) + recent.filter { it != key }).take(FLARE_EMOJI_RECENT_MAX)

/** The recent keys the current resource set still has, in stored order. */
fun flareVisibleRecentEmoji(recent: List<String>, available: Iterable<String>): List<String> {
    val known = available.toSet()
    return recent.filter { it in known }
}
