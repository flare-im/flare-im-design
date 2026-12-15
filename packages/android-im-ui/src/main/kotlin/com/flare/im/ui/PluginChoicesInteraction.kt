package com.flare.im.ui

internal fun PluginChoicesBlock.preview(chosen: Set<Int>): List<PluginChoice> {
    val visible = (chosen.take(3) + options.take(3).map { it.index }).distinct().take(3)
    return options.filter { it.index in visible }
}

internal val PluginTimeBlock.rangeEnd: Long? get() = endMs?.takeIf { countdown && it > atMs }

internal fun PluginTimeBlock.timer(now: Long, strings: FlareStrings): PluginCountdown? {
    if (!countdown) return null
    val end = rangeEnd ?: return PluginViewFormat.countdown(atMs, now, strings)
    if (now >= end) return PluginCountdown(strings.pluginViewEnded, null)
    if (now >= atMs) return PluginCountdown(strings.pluginViewStepCurrent, (end - now).coerceAtMost(Int.MAX_VALUE.toLong()).toInt())
    return PluginViewFormat.countdown(atMs, now, strings, untilStart = true)
}

internal fun PluginViewModel.replyDeadline() = blocks.filterIsInstance<PluginTimeBlock>().mapNotNull { it.rangeEnd }.minOrNull()

/**
 * The choices blocks' local state: drafts by block position and the submit awaiting the host. A
 * submitted selection shows at once and pauses the block until a new view arrives (the truth) or the host reports a
 * failure (`error` turns non-empty, or the host settles — `settleToken` moves, or `busyActionId` leaves the action —
 * while `error` or `formErrors` is set), which reverts it. A clean settle keeps the mark until the new view.
 */
internal data class PluginChoicesInteraction(
    val drafts: Map<Int, List<Int>> = emptyMap(),
    val pending: Pending? = null,
) {
    data class Pending(val block: Int, val actionId: String, val selection: List<Int>)

    fun isInteractive(block: PluginChoicesBlock, index: Int, locked: Boolean): Boolean =
        block.action != null && block.action.disabledReason == null && !block.closed && !locked && pending?.block != index

    /** The indices drawn as chosen: the submit awaiting the host, else the draft, else the view's. */
    fun shown(block: PluginChoicesBlock, index: Int): List<Int> {
        pending?.takeIf { it.block == index }?.let { return it.selection }
        if (block.action != null && !block.closed) return drafts[index] ?: block.selection
        return block.selection
    }

    /**
     * The submit key needs a non-empty draft that differs from the view's selection and fits the cap (a selection
     * above a lowered cap has to shrink first).
     */
    fun submitEnabled(block: PluginChoicesBlock, index: Int): Boolean {
        val draft = drafts[index] ?: return false
        val cap = block.cap
        return draft.isNotEmpty() && draft.toSet() != block.selection.toSet() && (cap == null || draft.size <= cap)
    }

    /**
     * Whether the cap holds [option] back (spec rules.maxSelections): the draft is full and does not hold it. The
     * options in the draft stay tappable, so unticking one frees the rest.
     */
    fun capped(block: PluginChoicesBlock, index: Int, option: Int): Boolean {
        val cap = block.cap ?: return false
        val draft = shown(block, index)
        return draft.size >= cap && option !in draft
    }

    /** Whether [option] takes a tap: the block can be chosen and the cap does not hold the option back. */
    fun optionEnabled(block: PluginChoicesBlock, index: Int, option: Int, locked: Boolean): Boolean =
        isInteractive(block, index, locked) && !capped(block, index, option)

    /** Only RSVP replies are immediate. A single pick replaces the draft, a multiple pick toggles an option. */
    fun tap(block: PluginChoicesBlock, index: Int, option: Int, locked: Boolean): Pair<PluginChoicesInteraction, List<Int>?> {
        if (!optionEnabled(block, index, option, locked) || block.options.none { it.index == option }) return this to null
        if (block.multiple) {
            val draft = (drafts[index] ?: block.selection).toMutableSet()
            if (!draft.remove(option)) draft.add(option)
            return copy(drafts = drafts + (index to draft.sorted())) to null
        }
        if (option in block.selection) return cancel(index) to null
        if (block.action?.id == "rsvp") return this to listOf(option)
        return copy(drafts = drafts + (index to listOf(option))) to null
    }

    fun cancel(index: Int): PluginChoicesInteraction = copy(drafts = drafts - index)

    /** The draft to submit, ascending. An unchanged or locked block has nothing to submit. */
    fun submission(block: PluginChoicesBlock, index: Int, locked: Boolean): List<Int>? {
        if (!isInteractive(block, index, locked) || !submitEnabled(block, index)) return null
        return drafts[index]
    }

    /** The selection went to the host: it shows until settled. */
    fun submitted(index: Int, actionId: String, selection: List<Int>): PluginChoicesInteraction =
        copy(drafts = drafts - index, pending = Pending(index, actionId, selection.sorted()))

    /** A new view is the truth. */
    fun viewChanged(): PluginChoicesInteraction = PluginChoicesInteraction()

    fun revert(): PluginChoicesInteraction {
        val p = pending ?: return this
        return PluginChoicesInteraction(drafts = drafts - p.block, pending = null)
    }

    fun errorChanged(old: String?, new: String?): PluginChoicesInteraction =
        if (!new.isNullOrEmpty() && new != old) revert() else this

    /** The fallback settle: `busyActionId` left the pending action. */
    fun busyActionChanged(
        old: String?,
        new: String?,
        error: String?,
        formErrors: List<PluginFormError> = emptyList(),
    ): PluginChoicesInteraction =
        if (old != null && old != new && pending?.actionId == old) settled(error, formErrors) else this

    /**
     * The host settled the action (`settleToken` moved): a result with an error or form errors reverts the submit, read
     * now, so the same error text as before still reverts; a clean one keeps the mark until the new view.
     */
    fun settled(error: String?, formErrors: List<PluginFormError> = emptyList()): PluginChoicesInteraction =
        if (pluginResultFailed(error, formErrors)) revert() else this

    /**
     * One host change, seen whole: a new error reverts; `settleToken` moving or `busyActionId` leaving the pending
     * action settles. Signals arriving together settle once (settling is idempotent).
     */
    fun hostChanged(old: PluginHostSignal, new: PluginHostSignal): PluginChoicesInteraction {
        var next = errorChanged(old.error, new.error)
        if (new.settleToken != old.settleToken) next = next.settled(new.error, new.formErrors)
        return next.busyActionChanged(old.busyActionId, new.busyActionId, new.error, new.formErrors)
    }
}
