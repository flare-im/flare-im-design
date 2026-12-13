package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals

/**
 * FR-044: one index letter per character, on all four kits. Vue and SwiftUI read the platform's pinyin
 * collation; Flutter and Compose read the table generated from it. A kit that disagrees here has a defect,
 * not a dialect — 曾 was Z on Flutter and C everywhere else for three rounds because nothing compared them.
 */
class ContactIndexVectorsTest {
    private val table = SpecTables.table("contact-index-vectors.json")

    @Test fun readsEveryCharacterTheWayTheSharedTableSays() {
        val letters = table.obj("letters")!!
        assertEquals(55, letters.size, "the table lost characters")
        val wrong = letters.entries.mapNotNull { (character, letter) ->
            val actual = contactIndexLetter(character as String, null)
            if (actual == letter) null else "$character: $actual (table says $letter)"
        }
        assertEquals(emptyList(), wrong)
    }

    @Test fun stillReadsTheCharactersIcuUsedToMissBelowApi29() {
        for (character in table.obj("groups")!!.str("formerlyMissing")!!) {
            assertNotEquals(CONTACT_INDEX_OTHER, contactIndexLetter(character.toString(), null), character.toString())
        }
    }
}
