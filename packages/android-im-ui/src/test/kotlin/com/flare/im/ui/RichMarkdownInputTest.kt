package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class RichMarkdownInputTest {
    @Test fun defaultToolsUseTheCurrentKitLanguageAndCanBeIndividuallyOverridden() {
        val strings = FlareStrings {
            composerFormatBold = "Bold"
            composerFormatItalic = "Italic"
            composerFormatCode = "Code"
            composerFormatBullet = "Bullet"
            composerFormatLink = "Link"
        }
        val labels = richMarkdownLabels(strings)
        assertEquals(FlareRichMarkdownLabels("Bold", "Italic", "Code", "Bullet", "Link"), labels)
        assertEquals(richMarkdownLabels(FlareStrings()), FlareRichMarkdownLabels())
        assertEquals("URL", labels.copy(link = "URL").link)
    }

    @Test fun formattingKeepsTheWholeDraftOrRefusesAnEditThatCannotFit() {
        assertEquals("**text**", markdownEdit("text", "**", "**", 8))
        assertNull(markdownEdit("text", "**", "**", 7))
        assertEquals("[item](url)", markdownEdit("item", "[", "](url)", null))
        assertEquals("text\n- ", markdownEdit("text", "", "\n- ", null))
    }
}
