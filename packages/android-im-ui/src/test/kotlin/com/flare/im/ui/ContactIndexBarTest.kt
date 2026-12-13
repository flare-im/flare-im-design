package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class ContactIndexBarTest {
    private val letters = ('A'..'Z').map { it.toString() } + CONTACT_INDEX_OTHER
    private val side = FlareSizes.touchTargetMin.value.toInt()

    @Test fun indexButtonsOnlyGrowForLargeText() {
        val minimum = FlareSizes.touchTargetMin
        assertEquals(minimum, contactIndexSide(minimum / 2))
        assertEquals(minimum, contactIndexSide(minimum))
        assertEquals(minimum * 2, contactIndexSide(minimum * 2))
    }

    @Test fun aShortIndexCompactsWholeButtonsAndPreservesItsEnds() {
        val all = contactIndexSlots(letters, side * letters.size, side)
        assertEquals(letters, all.map { it.displayed(null) })
        val compact = contactIndexSlots(letters, side * 7 - 1, side)
        assertEquals(6, compact.size)
        assertEquals(letters.first(), compact.first().displayed(null))
        assertEquals(letters.last(), compact.last().displayed(null))
        assertEquals(letters, compact.flatMap { it.letters })
        assertTrue(contactIndexSlots(letters, side - 1, side).isEmpty())
    }

    @Test fun slidingInEitherDirectionReachesEveryLetterEvenWithOnlyOneButton() {
        for (count in 1..letters.size) {
            val height = count * side
            val slots = contactIndexSlots(letters, height, side)
            val reached = (-side..height + side).map { y ->
                contactIndexDragLetter(slots, y.toFloat(), side)
            }
            assertEquals(letters.first(), reached.first())
            assertEquals(letters.last(), reached.last())
            assertEquals(letters, reached.distinct())
            assertEquals(letters.reversed(), reached.reversed().distinct())
            for (letter in letters) {
                assertEquals(1, slots.count { it.displayed(letter) == letter })
            }
        }
    }

    @Test fun spokenJumpNamesFollowTheSharedTranslations() {
        val copy = SpecTables.strings("app/common.json").obj("contacts.indexLetter")!!
        for (letter in letters) {
            assertEquals(copy.str("zh-CN")!!.replace("{letter}", letter), FlareAppStrings.zhCN.contactsIndexLetter(letter))
            assertEquals(copy.str("en-US")!!.replace("{letter}", letter), FlareAppStrings.enUS.contactsIndexLetter(letter))
        }
    }

    @Test fun everyOmittedLetterHasItsOwnSpokenActionAndTarget() {
        val strings = FlareAppStrings.zhCN
        val compact = contactIndexSlots(letters, side * 5, side)
        for (slot in compact) {
            for (displayed in slot.letters) {
                val jumps = mutableListOf<String>()
                val actions = slot.otherActions(displayed, strings) { jumps.add(it) }
                val others = slot.letters.filterNot { it == displayed }
                assertEquals(others.map { strings.contactsIndexLetter(it) }, actions.map { it.label })
                for (action in actions) assertTrue(action.action())
                assertEquals(others, jumps)
            }
        }
    }

    @Test fun jumpsCountSectionHeadersAndRowsAfterFiltering() {
        val contacts = listOf("Beth", "Ada", "123", "Andrew", "Chloe").map { Contact(id = it, name = it) }
        assertEquals(
            mapOf("A" to 0, "B" to 3, "C" to 5, CONTACT_INDEX_OTHER to 7),
            contactHeaderIndices(contactIndexGroups(contacts)),
        )
        val filtered = contacts.filterNot { it.name.startsWith('A') }
        assertEquals(
            mapOf("B" to 0, "C" to 2, CONTACT_INDEX_OTHER to 4),
            contactHeaderIndices(contactIndexGroups(filtered)),
        )
    }
}
