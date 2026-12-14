package com.flare.im.ui

import androidx.compose.ui.input.key.Key
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class GlobalSearchPanelTest {
    private val query = FlareSearchCriteria("word", "all")
    private val result = FlareSearchSnapshot(
        query, FlareSearchState.Success,
        SearchResultKind.entries.reversed().map {
            SearchResultGroup(it, it.name, listOf(SearchResultItem("shared", it, it.name)))
        },
    )

    @Test fun localRowsFollowTheVectorOrderEvenWhenDifferentKindsShareAnId() {
        val options = globalSearchLines(result, listOf(ConversationRowData("old", "Recent")), directory = null)
            .filterIsInstance<SearchLine.Option>().map { it.action }
        assertEquals(
            listOf(SearchResultKind.Contact, SearchResultKind.Group, SearchResultKind.Message, SearchResultKind.Service),
            options.filterIsInstance<FlareSearchAction.Open>().map { it.item.kind },
        )
        assertEquals(FlareSearchAction.Lookup, options.last())
    }

    @Test fun clearingDropsStaleResultsAndShowsSixConversationsThenBothShortcuts() {
        val cleared = result.copy(criteria = query.copy(query = "  "))
        val recent = (1..7).map { ConversationRowData("chat-$it", "Chat $it") }
        val shortcuts = listOf(
            SearchLine.QuickAccess, SearchLine.Option(FlareSearchAction.AddFriend),
            SearchLine.Option(FlareSearchAction.ServiceCenter),
        )
        val rows = globalSearchLines(cleared, recent, directory = null)
        assertEquals(
            listOf(SearchLine.RecentConversations) +
                recent.take(6).map { SearchLine.Option(FlareSearchAction.OpenRecent(it)) } + shortcuts,
            rows,
        )
        assertEquals(shortcuts, globalSearchLines(cleared, emptyList(), directory = null))
        val selected = initialSearchSelection(rows)
        assertEquals(1, selected)
        assertEquals(selected, searchKeyTarget(Key.Enter, rows, selected, false))
        assertEquals(1, initialSearchSelection(shortcuts))
    }

    @Test fun noQuickServiceEntryWhenTheCatalogIsEmpty() {
        val idle = result.copy(criteria = query.copy(query = ""), state = FlareSearchState.Idle)
        val rows = globalSearchLines(idle, emptyList(), directory = null, hasServices = false)
        assertEquals(listOf(SearchLine.QuickAccess, SearchLine.Option(FlareSearchAction.AddFriend)), rows)
        assertEquals(rows + SearchLine.Option(FlareSearchAction.ServiceCenter), globalSearchLines(idle, emptyList(), null, true))
    }

    @Test fun reopenFollowsTheActivatedIdentityAfterRowsReorderOrDisappear() {
        val rows = globalSearchLines(result, emptyList(), directory = null)
        val selected = rows[3].selectionKey()
        assertEquals("Group:shared", selected)
        assertEquals(3, initialSearchSelection(rows, selected))
        assertEquals(1, initialSearchSelection(rows.drop(2), selected))
        assertEquals(1, initialSearchSelection(rows.drop(4), selected))
        assertNull(rows.last().selectionKey())
        val recent = SearchLine.Option(FlareSearchAction.OpenRecent(ConversationRowData("shared", "Recent")))
        assertEquals(0, initialSearchSelection(listOf(recent) + rows, recent.selectionKey()))
    }

    @Test fun noAutomaticLookupOnEmptyResultsErrorsOrLoading() {
        val empty = result.copy(groups = emptyList())
        val lookup = SearchLine.Option(FlareSearchAction.Lookup)
        assertEquals(listOf(SearchLine.LocalEmpty, lookup), globalSearchLines(empty, emptyList(), null))
        assertEquals(listOf(SearchLine.Empty), globalSearchLines(empty, emptyList(), empty))
        assertEquals(emptyList(), globalSearchLines(empty.copy(state = FlareSearchState.Failure), emptyList(), null))
        assertTrue(globalSearchLines(result.copy(state = FlareSearchState.Loading), emptyList(), null).isEmpty())
        assertEquals(-1, initialSearchSelection(listOf(lookup)))
        assertNull(searchKeyTarget(Key.Enter, listOf(lookup), -1, composing = false))
    }

    @Test fun explicitDirectoryLookupKeepsLocalRowsAndMoreOpensTheMatchingScope() {
        val group = result.groups.last().copy(hasMore = true)
        val local = result.copy(groups = listOf(group))
        val remote = SearchResultItem("remote", SearchResultKind.Group, "Remote")
        val lookup = result.copy(groups = listOf(SearchResultGroup(SearchResultKind.Contact, "Directory", listOf(remote))))
        val lines = globalSearchLines(local, emptyList(), lookup)
        assertEquals(listOf(
            SearchLine.Heading(group.label), SearchLine.Option(FlareSearchAction.Open(group.items.single())),
            SearchLine.Option(FlareSearchAction.ViewAll(group)),
            SearchLine.Heading("Directory"), SearchLine.Option(FlareSearchAction.Open(remote)),
        ), lines)
        assertEquals(lines.take(3), globalSearchLines(local, emptyList(), lookup.copy(state = FlareSearchState.Loading)))
        val stale = lookup.copy(criteria = query.copy(query = "old"))
        assertEquals(lines.take(3) + SearchLine.Option(FlareSearchAction.Lookup), globalSearchLines(local, emptyList(), stale))
    }

    @Test fun arrowsSkipHeadingsAndEnterOpensTheFirstOrSelectedResult() {
        val rows = globalSearchLines(result, emptyList(), directory = null)
        val first = searchKeyTarget(Key.DirectionDown, rows, -1, false)!!
        val second = searchKeyTarget(Key.DirectionDown, rows, first, false)!!
        assertEquals(1, first)
        assertEquals(first, initialSearchSelection(rows))
        assertEquals(first, searchKeyTarget(Key.Enter, rows, -1, false))
        assertEquals(3, second)
        assertEquals(second, searchKeyTarget(Key.Enter, rows, second, false))
        assertEquals(first, searchKeyTarget(Key.DirectionUp, rows, second, false))
        assertEquals(rows.lastIndex, searchKeyTarget(Key.DirectionUp, rows, first, false))
        assertEquals(first, searchKeyTarget(Key.DirectionDown, rows, rows.lastIndex, false))
        assertNull(searchKeyTarget(Key.Enter, rows, 0, false))
    }

    @Test fun searchFieldsUseTheEntryEditorPickerAndPaletteMetrics() {
        val entry = searchFieldStyle(readOnly = true, quiet = false, compact = false, palette = false)
        assertEquals(40.dp, entry.height)
        assertEquals(44.dp, entry.height + entry.hitInset * 2)
        assertEquals(15.sp, entry.fontSize)
        assertEquals(16.dp, entry.icon)
        val editor = searchFieldStyle(false, false, false, false)
        assertEquals(44.dp, editor.height)
        assertEquals(15.sp, editor.fontSize)
        assertEquals(18.dp, editor.icon)
        assertTrue(editor.filled && entry.filled)
        val picker = searchFieldStyle(false, false, true, false)
        assertEquals(34.dp, picker.height)
        assertEquals(13.sp, picker.fontSize)
        assertEquals(12.dp, picker.inset)
        assertEquals(9.dp, picker.radius)
        val quiet = searchFieldStyle(false, true, false, false)
        assertEquals(48.dp, quiet.height)
        assertEquals(14.sp, quiet.fontSize)
        assertEquals(20.dp, quiet.icon)
        assertTrue(!quiet.filled)
        val palette = searchFieldStyle(false, false, false, true)
        assertEquals(17.sp, palette.fontSize)
        assertEquals(20.dp, palette.icon)
        assertTrue(!palette.filled)
    }

    @Test fun searchTabsLeaveSpaceAfterTheScopeBorderOnlyOnPhone() {
        val phone = FilterTabLayout(phone = true, quiet = false, search = true)
        val desktop = FilterTabLayout(phone = false, quiet = false, search = true)
        assertEquals(2.dp, phone.searchBorder)
        assertEquals(2.dp, desktop.searchBorder)
        assertEquals(14.dp, phone.gap)
        assertEquals(23.dp, desktop.gap)
        assertEquals(6.dp, phone.bottom) // 5 dp clearance plus the bar divider.
        assertEquals(1.dp, desktop.bottom)
        assertEquals(50.dp, phone.top + phone.minHeight + phone.bottom)
        assertEquals(44.dp, desktop.top + desktop.minHeight + desktop.bottom)
        for (mobile in listOf(true, false)) {
            val list = FilterTabLayout(phone = mobile, quiet = true, search = false)
            assertEquals(0.dp, list.searchBorder)
            assertEquals(if (mobile) 49.dp else 60.dp, list.top + list.minHeight + list.bottom)
        }
    }

    @Test fun wideSearchAnchorsToTheRailAndFitsSmallWindowsAndKeyboardInsets() {
        assertEquals(
            GlobalSearchPlacement(80.dp, 62.dp, 568.dp, 504.dp),
            globalSearchPlacement(1440.dp, 900.dp),
        )
        val narrow = globalSearchPlacement(600.dp, 500.dp)
        assertEquals(40.dp, narrow.top)
        assertEquals(512.dp, narrow.width)
        assertEquals(452.dp, narrow.height)
        val keyboard = globalSearchPlacement(600.dp, 150.dp)
        assertEquals(150.dp - 8.dp, keyboard.top + keyboard.height)
    }

    @Test fun sixRecentRowsLeaveTheEntireQuickAccessHeadingVisibleAtNormalScale() {
        val tabs = FilterTabLayout(phone = false, quiet = false, search = true)
        val header = SearchFieldStyle.Palette.height + 7.dp + 5.dp + 1.dp + tabs.minHeight + tabs.bottom
        val title = with(Density(1f)) { (FlareSizes.fontSizeSm * FlareTextRoles.ListRow.lineHeight).roundToPx().dp }
        val heading = FlareSizes.spacingMd + title + 5.dp
        val recent = SearchRowContent("Alex", id = "a")
        assertEquals(59.dp, recent.minHeight(wide = false))
        assertEquals(54.dp, recent.minHeight(wide = true))
        val throughQuickAccess = 4.dp + heading * 2 + recent.minHeight(wide = true) * RECENT_CONVERSATION_LIMIT
        assertEquals(398.dp, throughQuickAccess)
        for (height in listOf(600.dp, 720.dp, 900.dp)) {
            val panel = globalSearchPlacement(1440.dp, height)
            assertEquals(504.dp, panel.height)
            assertTrue(throughQuickAccess <= panel.height - 2.dp - header)
        }
    }

    @Test fun localFriendActionDoesNotLeakIntoRemoteProfilesOrGroups() {
        val contact = SearchResultItem("c", SearchResultKind.Contact, "Friend", "profile", "pic")
        val local = SearchRowContent.from(contact, friendHint = "Message")
        assertEquals("Message", local.meta)
        assertEquals("pic", local.avatarUrl)
        assertNull(local.subtitle)
        val remote = SearchRowContent.from(contact)
        assertNull(remote.meta)
        assertEquals("profile", remote.subtitle)
        val group = SearchRowContent.from(contact.copy(kind = SearchResultKind.Group), friendHint = "Message")
        assertNull(group.meta)
        assertNull(group.subtitle)
        assertEquals("profile", SearchRowContent.from(contact.copy(kind = SearchResultKind.Group)).subtitle)
        assertTrue(group.group)
        assertEquals(62.dp, 18.dp + FlareSizes.componentListAvatarSize + group.gap(wide = false))
        val message = SearchRowContent.from(contact.copy(kind = SearchResultKind.Message, meta = "09:30"))
        assertEquals("chats", message.icon)
        assertEquals(47.dp, 18.dp + FlareSizes.iconSizeMd + message.gap(wide = false))
        assertEquals(11.dp, message.gap(wide = true))
        assertEquals("profile", message.subtitle)
        assertNull(message.meta)
        assertEquals("tag", SearchRowContent.from(contact.copy(kind = SearchResultKind.Service, meta = "tag")).meta)
    }

    @Test fun highlightedTextUsesBrandInkAndSelectedHitsHaveAnUnderlineInEitherTheme() {
        for (colors in listOf(FlareColors.Light, FlareColors.Dark)) {
            val selected = highlightQuery("hello", "ell", colors, underline = true).spanStyles.single().item
            assertEquals(colors.primaryText, selected.color)
            assertEquals(TextDecoration.Underline, selected.textDecoration)
            assertNull(highlightQuery("hello", "ell", colors).spanStyles.single().item.textDecoration)
        }
    }

    @Test fun composingTextCannotSubmitOrStealTheCandidateKeys() {
        val value = TextFieldValue("  ni ", composition = TextRange(2, 4))
        assertNull(value.flareCommittedSearchQuery())
        assertEquals("ni", value.copy(composition = null).flareCommittedSearchQuery())
        assertEquals("", TextFieldValue(" ").flareCommittedSearchQuery())
        val rows = globalSearchLines(result, emptyList(), null)
        for (key in listOf(Key.DirectionUp, Key.DirectionDown, Key.Enter, Key.NumPadEnter)) {
            assertNull(searchKeyTarget(key, rows, 1, composing = true))
        }
    }
}
