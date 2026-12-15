package com.flare.im.ui

/** An action offered for one message. [id] is the stable id dispatched by both input surfaces. */
data class FlareMessageMenuEntry(
    val id: String,
    val label: String,
    /** A semantic icon name from the registry (`docs/ICON-LIBRARY.md`). */
    val icon: String,
    val enabled: Boolean = true,
)

/** Optional entries whose availability the host determines, with shared kit labels and glyphs. */
enum class FlareMessageHostAction(val id: String) {
    Scan("scan"), Report("report"), DeleteForMembers("deleteForMembers");

    fun entry(strings: FlareStrings): FlareMessageMenuEntry = when (this) {
        Scan -> FlareMessageMenuEntry(id, strings.messageActionScan, "scan")
        Report -> FlareMessageMenuEntry(id, strings.report, "flag")
        DeleteForMembers -> FlareMessageMenuEntry(id, strings.messageActionDeleteForMembers, "delete")
    }
}

/**
 * What can be done with one message right now: the `can*` flags of the core's action availability
 * (`domain::message_actions`), under the core's names. The host asks the core and hands the answer
 * to [MessageActionSheet], which turns it into the standard actions.
 */
data class FlareMessageActionAvailability(
    val canReply: Boolean = false,
    val canForward: Boolean = false,
    val canCopy: Boolean = false,
    val canEdit: Boolean = false,
    val canDelete: Boolean = false,
    val canRecall: Boolean = false,
    val canPin: Boolean = false,
    val canUnpin: Boolean = false,
    val canReact: Boolean = false,
    val canMultiSelect: Boolean = false,
    val canSave: Boolean = false,
    val canResend: Boolean = false,
) {
    companion object {
        /** The core's answer as the SDK returns it (camelCase JSON); a flag that is not `true` is off. */
        fun fromJson(json: Map<String, Any?>) = FlareMessageActionAvailability(
            canReply = json["canReply"] == true,
            canForward = json["canForward"] == true,
            canCopy = json["canCopy"] == true,
            canEdit = json["canEdit"] == true,
            canDelete = json["canDelete"] == true,
            canRecall = json["canRecall"] == true,
            canPin = json["canPin"] == true,
            canUnpin = json["canUnpin"] == true,
            canReact = json["canReact"] == true,
            canMultiSelect = json["canMultiSelect"] == true,
            canSave = json["canSave"] == true,
            canResend = json["canResend"] == true,
        )
    }
}

/** Quick reactions the sheet offers when the host passes none; the same set on every platform. */
val flareQuickReactions: List<String> = listOf("👍", "❤️", "😂", "😮", "😢", "🎉")

/**
 * Copy uses plain text or an original card title. A preview token, placeholder, ID or link is never a title.
 */
fun flareMessageCopyText(content: FlareMessageContent?): String? = when (content) {
    is FlareTextContent -> content.text
    is FlareRichTextContent -> content.plainText
    is FlareCardContent -> content.title.takeUnless { content.titleIsFallback || it.trim() == content.userId }
    is FlareLinkCardContent -> content.title.takeUnless { it.trim() == content.url.trim() }
    is FlareAnnouncementContent -> content.title.takeUnless { content.titleIsFallback || it.trim() == content.id }
    else -> null
}?.takeIf { it.isNotBlank() }

/**
 * Returns the legal standard entries for this snapshot. [hidden] excludes ids the host has not wired.
 * Copy needs actual text, and [mediaSaved] replaces Save with Locate while the file is available.
 * Add any host entries before passing the ids to [flareLayoutMessageMenu].
 */
fun messageMenuActions(
    availability: FlareMessageActionAvailability,
    strings: FlareStrings,
    hidden: Set<String> = emptySet(),
    content: FlareMessageContent? = null,
    mediaSaved: Boolean = false,
    compact: Boolean = true,
    imageIndex: Int? = null,
): List<FlareMessageMenuEntry> = buildList {
    val a = availability
    fun offer(allowed: Boolean, id: String, label: String, icon: String) {
        if (allowed && id !in hidden) add(FlareMessageMenuEntry(id, label, icon))
    }
    offer(a.canReply, "reply", strings.messageActionReply, "reply")
    offer(a.canForward, "forward", strings.messageActionForward, "forward")
    offer(a.canRecall, "recall", strings.messageActionRecall, "recall")
    offer(a.canResend, "resend", strings.messageActionResend, "refresh")
    offer(a.canMultiSelect, "multiSelect", strings.messageActionMultiSelect, "multi-select")
    offer(a.canDelete, "mark", strings.messageActionMark, "mark")
    offer(a.canPin, "pin", strings.messageActionPin, "pin")
    // A pin for this reader only: its own name, so it never shares the pin's glyph in one sheet.
    offer(a.canPin, "pinSelf", strings.messageActionPinSelf, "pin-self")
    offer(a.canUnpin, "unpin", strings.messageActionUnpin, "unpin")
    val copyLabel = when (content) {
        is FlareCardContent, is FlareLinkCardContent, is FlareAnnouncementContent -> strings.messageActionCopyTitle
        else -> strings.messageActionCopy
    }
    offer(a.canCopy && flareMessageCopyText(content) != null, "copy", copyLabel, "copy")
    offer(a.canMultiSelect, "preview", strings.messageActionPreview, "eye")
    val album = content as? FlareImageGroupContent
    if (album == null || (imageIndex != null && imageIndex in album.images.indices)) {
        val suffix = if (album != null && imageIndex != null) " · ${imageIndex + 1}/${album.images.size}" else ""
        if (mediaSaved) offer(a.canSave, "locate", mediaLocateLabel(strings, compact) + suffix, "folder")
        else offer(a.canSave, "save", strings.messageActionSave + suffix, "download")
    }
    offer(a.canEdit, "edit", strings.messageActionEdit, "edit")
    offer(a.canDelete, "deleteSelf", strings.messageActionDeleteSelf, "delete")
}
