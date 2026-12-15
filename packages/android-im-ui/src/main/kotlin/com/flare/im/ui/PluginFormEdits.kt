package com.flare.im.ui

/** The viewer's original value for a resolved edit action. */
data class PluginTextEdit(val inputId: String, val value: String) {
    internal fun unchanged(draft: Map<String, Any?>): Boolean {
        val next = PluginFormRules.trimmed(draft[inputId] as? String ?: "")
        return next.isEmpty() || next == PluginFormRules.trimmed(value)
    }
}

internal data class PluginOptionError(val index: Int, val issue: PluginFormIssue)

internal fun PluginFormState.optionError(input: PluginInput): PluginOptionError? {
    val limit = PluginFormRules.maxLength(input)
    val seen = mutableSetOf<String>()
    for ((index, row) in rows(input.id).withIndex()) {
        val text = PluginFormRules.trimmed(row)
        val error = when {
            text.isBlank() -> PluginFormIssue.Required
            !seen.add(text) -> PluginFormIssue.DuplicateItem
            limit != null && PluginFormRules.length(text) > limit -> PluginFormIssue.TooLong
            else -> continue
        }
        return PluginOptionError(index, error)
    }
    return null
}

/** Only ordinary form values may enter a session draft. */
internal fun PluginFormState.savedDraft(inputs: List<PluginInput>): Map<String, Any?> = inputs.filter {
    it.visibleIn(draft) && it.kind in setOf(PluginInputKind.Text, PluginInputKind.Options, PluginInputKind.Toggle,
        PluginInputKind.Select, PluginInputKind.Number, PluginInputKind.Datetime)
}.associate { it.id to draft[it.id] }
