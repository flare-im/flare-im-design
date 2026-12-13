package com.flare.im.ui

/**
 * A host's local history for the current account. Supply the keys and their matching writer together
 * so switching accounts changes the source and destination as one binding. No storage lives in the kit.
 */
class FlareEmojiRecents(val keys: List<String>, val onUse: (String) -> Unit)
