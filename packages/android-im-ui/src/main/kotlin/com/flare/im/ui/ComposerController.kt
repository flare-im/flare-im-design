package com.flare.im.ui

/** In-memory selection only. IME composition and explicit picker choices are never persisted. */
data class FlareDraftSelection(val text: String, val start: Int, val end: Int)

class FlareComposerController(text: String, saved: FlareDraftSelection? = null) {
    var selection = saved?.takeIf { it.text == text && it.start in 0..text.length && it.end in 0..text.length }
        ?: FlareDraftSelection(text, text.length, text.length)
        internal set
    private val picks = mutableListOf<IntRange>()
    val mentionsEveryone: Boolean get() = picks.isNotEmpty()

    internal fun pickedEveryone(token: String, caret: Int) {
        val start = caret - token.length
        if (start >= 0 && selection.text.startsWith(token, start)) {
            picks.add(start until caret - 1) // Trailing separator may be deleted.
        }
    }

    internal fun change(text: String) {
        val old = selection.text
        if (text == old) return
        selection = FlareDraftSelection(text, text.length, text.length)
        if (picks.isEmpty()) return
        val left = old.commonPrefixWith(text).length
        val shift = text.length - old.length
        var right = old.length
        while (right > left && right + shift > left && old[right - 1] == text[right + shift - 1]) right--
        for (i in picks.indices.reversed()) {
            val range = picks[i]
            val moved = when {
                range.first >= right -> (range.first + shift)..(range.last + shift)
                range.last < left -> range
                else -> null
            }
            if (moved == null || text.getOrNull(moved.last + 1)?.isWhitespace() == false) picks.removeAt(i)
            else picks[i] = moved
        }
    }
}
