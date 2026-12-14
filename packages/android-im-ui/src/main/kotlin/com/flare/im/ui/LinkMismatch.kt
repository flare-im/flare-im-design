package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextDirection
import java.net.URI

/** Only hosts and non-default ports may reach the warning. Never include user info, paths or queries. */
internal data class FlareLinkMismatch(val source: String, val destination: String) {
    companion object {
        private val separator = Regex("""[\s·，。；：、！？（）《》“”<>()"',;|]+""")
        private val fileName = Regex(
            """\.(?:c|cpp|dart|go|h|java|js|json|jsx|kt|md|mjs|py|rb|rs|sh|swift|ts|tsx|txt|ya?ml)$""",
            RegexOption.IGNORE_CASE,
        )
        private val suffix = Regex("""[a-z]{2,}|xn--[a-z0-9-]+""")
        private val ipv4 = Regex("""(?:\d{1,3}\.){3}\d{1,3}""")

        /** A caption may contain both a file name and a separate claim about the link's source. */
        fun check(url: String, label: String?): FlareLinkMismatch? {
            if (label.isNullOrBlank()) return null
            val target = webAddress(url) ?: return null
            for (token in separator.splitToSequence(label)) {
                val explicit = "://" in token
                if (!explicit && (('.' !in token && ':' !in token) || fileName.containsMatchIn(token))) continue
                val shown = webAddress(token) ?: continue
                if (!explicit && (!shown.userInfo.isNullOrEmpty() || !isSite(shown.site))) continue
                if (!sameSite(shown, target)) return FlareLinkMismatch(shown.address, target.address)
            }
            return null
        }

        private fun isSite(host: String): Boolean = ':' in host || ipv4.matches(host) ||
            ('.' in host && suffix.matches(host.substringAfterLast('.')))

        private fun sameSite(shown: URI, target: URI): Boolean {
            val a = shown.site
            val b = target.site
            return shown.extraPort == target.extraPort && (a == b || a.endsWith(".$b") || b.endsWith(".$a"))
        }
    }
}

private fun webAddress(url: String): URI? = safeExternalUrl(url)?.let(::URI)
private val URI.site get() = host.lowercase().removeSuffix(".")
private val URI.extraPort get() = port.takeUnless { it == -1 || it == (if (scheme.equals("https", true)) 443 else 80) }
private val URI.address get() = site + (extraPort?.let { ":$it" } ?: "")

internal fun flareLinkCardDomain(url: String): String = webAddress(url)?.site.orEmpty()

/** A mismatch offers only a way back to the message, even when the host has a custom link handler. */
@Composable
internal fun LinkMismatchWarning(mismatch: FlareLinkMismatch, onClose: () -> Unit) {
    val strings = LocalFlareAppStrings.current
    val colors = flareColors()
    val address = TextStyle(textDirection = TextDirection.Ltr, color = colors.textPrimary)
    Modal(
        title = strings.chatLinkSourceWarning,
        onClose = onClose,
        footer = { Button(label = strings.chatBackToChat, onClick = onClose) },
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
            Text(strings.chatLinkMismatch, color = colors.textPrimary)
            Text(strings.chatLinkSource, color = colors.textSecondary)
            Text(mismatch.source, style = address)
            Text(strings.chatLinkDestination, color = colors.textSecondary)
            Text(mismatch.destination, style = address)
        }
    }
}

@Composable
internal fun rememberLinkWarning(mismatch: FlareLinkMismatch): () -> Unit {
    var open by remember(mismatch) { mutableStateOf(false) }
    if (open) LinkMismatchWarning(mismatch) { open = false }
    return { open = true }
}
