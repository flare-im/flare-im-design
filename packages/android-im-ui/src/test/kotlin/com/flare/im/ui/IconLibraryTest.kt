package com.flare.im.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Collections
import androidx.compose.material.icons.outlined.Tune
import androidx.compose.material.icons.automirrored.outlined.HelpOutline
import androidx.compose.material.icons.outlined.Sell
import androidx.compose.material.icons.outlined.CloudOff
import androidx.compose.material.icons.outlined.AddComment
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.SentimentSatisfiedAlt
import androidx.compose.material.icons.outlined.FilterList
import androidx.compose.material.icons.outlined.BorderColor
import androidx.compose.material.icons.automirrored.outlined.RotateRight
import androidx.compose.material.icons.automirrored.outlined.ScreenShare
import androidx.compose.material.icons.automirrored.outlined.Send
import androidx.compose.material.icons.automirrored.outlined.Undo
import androidx.compose.material.icons.automirrored.outlined.VolumeOff
import androidx.compose.material.icons.automirrored.outlined.VolumeUp
import androidx.compose.material.icons.filled.PushPin
import androidx.compose.material.icons.filled.PeopleOutline
import androidx.compose.material.icons.outlined.AccountBalanceWallet
import androidx.compose.material.icons.outlined.AdminPanelSettings
import androidx.compose.material.icons.outlined.AlternateEmail
import androidx.compose.material.icons.outlined.Apps
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.BookmarkAdd
import androidx.compose.material.icons.outlined.BookmarkBorder
import androidx.compose.material.icons.outlined.BugReport
import androidx.compose.material.icons.outlined.AttachFile
import androidx.compose.material.icons.outlined.CallEnd
import androidx.compose.material.icons.outlined.Cameraswitch
import androidx.compose.material.icons.outlined.Checklist
import androidx.compose.material.icons.outlined.ChevronLeft
import androidx.compose.material.icons.outlined.CloseFullscreen
import androidx.compose.material.icons.outlined.CommentsDisabled
import androidx.compose.material.icons.outlined.ContactPage
import androidx.compose.material.icons.outlined.DeleteSweep
import androidx.compose.material.icons.outlined.DoneAll
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Extension
import androidx.compose.material.icons.outlined.ExpandLess
import androidx.compose.material.icons.outlined.Flag
import androidx.compose.material.icons.outlined.FormatQuote
import androidx.compose.material.icons.outlined.Groups
import androidx.compose.material.icons.outlined.Key
import androidx.compose.material.icons.outlined.Keyboard
import androidx.compose.material.icons.outlined.MarkChatUnread
import androidx.compose.material.icons.outlined.Merge
import androidx.compose.material.icons.outlined.MicOff
import androidx.compose.material.icons.outlined.MicNone
import androidx.compose.material.icons.outlined.MoveToInbox
import androidx.compose.material.icons.outlined.MyLocation
import androidx.compose.material.icons.outlined.OpenInFull
import androidx.compose.material.icons.outlined.Pause
import androidx.compose.material.icons.outlined.PersonRemove
import androidx.compose.material.icons.outlined.PlayArrow
import androidx.compose.material.icons.outlined.Report
import androidx.compose.material.icons.outlined.Storage
import androidx.compose.material.icons.outlined.Tag
import androidx.compose.material.icons.outlined.TextFormat
import androidx.compose.material.icons.outlined.Translate
import androidx.compose.ui.graphics.vector.PathNode
import androidx.compose.material.icons.outlined.Unarchive
import androidx.compose.material.icons.outlined.VideocamOff
import androidx.compose.material.icons.outlined.ZoomIn
import androidx.compose.material.icons.outlined.ZoomOut
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The icon registry contract: the same 128 kebab-case names, in the same order, as the other three kits. */
class IconLibraryTest {
    private val canonical = listOf(
        "search", "send", "more", "back", "close", "check", "add", "remove", "edit", "delete",
        "heart", "comment", "chats", "moments", "share", "camera", "image", "location", "mic", "phone",
        "video", "settings", "person", "people", "person-add", "star", "download", "link", "emoji", "file",
        "folder", "notification", "mute", "copy", "forward", "reply", "refresh", "chevron-down", "chevron-right", "arrow-down",
        "warning", "info", "success", "error", "calendar", "clock", "eye", "eye-off", "lock", "qr",
        "block", "tag", "announcement", "theme", "language", "devices", "logout", "pin", "poll",
        "recall", "unpin", "merge-forward", "multi-select", "quote", "reaction", "translate", "mention", "read", "mark",
        "rich-text", "attachment", "mark-unread", "archive", "unarchive", "clear-history", "mic-off", "camera-off", "speaker", "speaker-off",
        "end-call", "switch-camera", "screen-share", "play", "pause", "expand", "collapse", "zoom-in", "zoom-out", "rotate",
        "group", "admin", "remove-member", "transfer-owner", "silence", "report", "reports", "chevron-up", "chevron-left", "keyboard", "mini-app",
        "pin-self", "diagnostics", "card", "id", "join-request", "storage",
        "red-packet", "plugin", "locate", "wallet", "scan", "flashlight", "chart", "gift",
        "images", "key", "sliders", "help", "tags", "compose", "cloud-off", "message-circle-plus",
        "globe", "flag", "user-round", "smile", "list-filter", "pencil-line",
    )

    @Test fun kebabCaseNamesInCanonicalOrder() {
        assertEquals(128, flareIconNames.size)
        assertEquals(listOf("list-filter", "pencil-line"), flareIconNames.takeLast(2))
        assertEquals(canonical, flareIconNames)
        assertEquals(flareIconNames.size, flareIconNames.toSet().size, "names are unique")
        for (name in flareIconNames) assertTrue(Regex("^[a-z]+(-[a-z]+)*$").matches(name), "$name is kebab-case")
    }

    @Test fun theComposerUsesAnOutlineMicrophone() {
        assertEquals(Icons.Outlined.MicNone, flareIconVector("mic"))
    }

    @Test fun bothContactsAreOutlined() {
        assertEquals(Icons.Filled.PeopleOutline, flareIconVector("people"))
    }

    @Test fun thePublishGlyphHasASquarePencilAndEraser() {
        val glyph = flareIconVector("compose")
        val path = glyph.root.iterator().asSequence().filterIsInstance<androidx.compose.ui.graphics.vector.VectorPath>().single()
        assertEquals(listOf(PathNode.MoveTo(7f, 17f), PathNode.MoveTo(9f, 15f), PathNode.MoveTo(22.92f, 2.48f)),
            path.pathData.filterIsInstance<PathNode.MoveTo>())
    }

    @Test fun theComposerUsesPairedOutlineResizeArrows() {
        for (name in listOf("expand", "collapse")) {
            val glyph = composerToolIcon(name)
            val path = glyph.root.iterator().asSequence().filterIsInstance<androidx.compose.ui.graphics.vector.VectorPath>().single()
            assertNull(path.fill)
            assertEquals(1.7f, path.strokeLineWidth)
            val tips = if (name == "expand") listOf(PathNode.LineTo(13f, 11f), PathNode.LineTo(11f, 13f))
                else listOf(PathNode.LineTo(21f, 3f), PathNode.LineTo(3f, 21f))
            assertEquals(tips, path.pathData.filterIsInstance<PathNode.LineTo>())
        }
        assertEquals(flareIconVector("mic"), composerToolIcon("mic"))
    }

    @Test fun prototypeGlyphs() {
        assertEquals(Icons.AutoMirrored.Outlined.Send, flareIconVector("send"))
        assertTrue(flareIconVector("send").autoMirror)
        val expected = mapOf(
            "images" to Icons.Outlined.Collections,
            "key" to Icons.Outlined.Key,
            "sliders" to Icons.Outlined.Tune,
            "help" to Icons.AutoMirrored.Outlined.HelpOutline,
            "tags" to Icons.Outlined.Sell,
            "compose" to FlareEditSquareGlyph,
            "cloud-off" to Icons.Outlined.CloudOff,
            "message-circle-plus" to Icons.Outlined.AddComment,
            "globe" to Icons.Outlined.Language,
            "flag" to Icons.Outlined.Flag,
            "user-round" to Icons.Outlined.Person,
            "smile" to Icons.Outlined.SentimentSatisfiedAlt,
            "list-filter" to Icons.Outlined.FilterList,
            "pencil-line" to Icons.Outlined.BorderColor,
        )
        assertEquals(canonical.takeLast(expected.size), expected.keys.toList())
        for ((name, glyph) in expected) assertEquals(glyph, flareIconVector(name), name)
        assertEquals(flareIconVector("user-round"), flareIconVector("person"))
        assertEquals(FlarePinGlyph, flareIconVector("pin"))
    }

    @Test fun everyNameResolvesAndNothingElseDoes() {
        for (name in flareIconNames) assertNotNull(flareIconVectorOrNull(name), "$name has a glyph")
        assertNull(flareIconVectorOrNull("heart-filled"), "heart-filled was removed")
        assertNull(flareIconVectorOrNull("bookmark"), "bookmark was removed")
        assertNull(flareIconVectorOrNull("videoCall"), "header aliases are not registry names")
        // A name outside the registry draws the shared fallback, the plugin glyph — never a question mark.
        assertEquals(Icons.Outlined.Extension, flareIconVector("no-such-icon"))
    }

    @Test fun redPacketIsTheKitsOwnLineGlyph() {
        val glyph = flareIconVector("red-packet")
        assertEquals(FlareRedPacketGlyph, glyph)
        assertEquals(24f, glyph.viewportWidth)
        assertEquals(24f, glyph.viewportHeight)
    }

    /**
     * `rich-text` is the kit's own "T", Lucide `Type` on the 24 grid: a bar from 4 to 20 whose ends turn down to 7, a
     * stem from 4 to 20 and a foot from 9 to 15 — not Material's TextFormat, an underlined A.
     */
    @Test fun richTextIsTheKitsOwnT() {
        val glyph = flareIconVector("rich-text")
        assertEquals(FlareRichTextGlyph, glyph)
        assertTrue(glyph != Icons.Outlined.TextFormat)
        assertEquals(24f, glyph.viewportWidth)
        val path = glyph.root.iterator().asSequence().filterIsInstance<androidx.compose.ui.graphics.vector.VectorPath>().single()
        assertEquals(2f, path.strokeLineWidth)
        assertNull(path.fill, "a line glyph, tinted by its stroke")
        val nodes = path.pathData
        assertEquals(
            listOf(
                PathNode.MoveTo(12f, 4f), PathNode.VerticalTo(20f),
                PathNode.MoveTo(4f, 7f), PathNode.VerticalTo(5f),
                PathNode.ArcTo(1f, 1f, 0f, false, true, 5f, 4f), PathNode.HorizontalTo(19f),
                PathNode.ArcTo(1f, 1f, 0f, false, true, 20f, 5f), PathNode.VerticalTo(7f),
                PathNode.MoveTo(9f, 20f), PathNode.HorizontalTo(15f),
            ),
            nodes,
        )
    }

    /** `plugin` is the generic plugin glyph a plugin's "+" tile draws when its icon is not a registry name. */
    @Test fun pluginIsAPuzzlePiece() {
        assertEquals("plugin", flareIconNames[107])
        assertEquals(Icons.Outlined.Extension, flareIconVector("plugin"))
    }

    /** `locate`: the location picker's "use current location" key, a crosshair unlike the `location` pin. */
    @Test fun locateIsACrosshair() {
        assertEquals("locate", flareIconNames[108])
        assertEquals(Icons.Outlined.MyLocation, flareIconVector("locate"))
        assertNotEquals(flareIconVector("location"), flareIconVector("locate"))
    }

    /** `wallet` keeps its original registry position: the 我 page's wallet entry. */
    @Test fun walletKeepsItsCanonicalPosition() {
        assertEquals("wallet", flareIconNames[109])
        assertEquals(Icons.Outlined.AccountBalanceWallet, flareIconVector("wallet"))
    }

    @Test fun errorIsTheExclamationCircleNotCancel() {
        assertEquals(Icons.Outlined.ErrorOutline, flareIconVector("error"))
    }

    @Test fun addedNamesDrawTheirOwnConcept() {
        val expected = mapOf(
            "recall" to Icons.AutoMirrored.Outlined.Undo,
            "unpin" to Icons.Filled.PushPin,
            "merge-forward" to Icons.Outlined.Merge,
            "multi-select" to Icons.Outlined.Checklist,
            "quote" to Icons.Outlined.FormatQuote,
            "reaction" to Icons.Outlined.SentimentSatisfiedAlt,
            "translate" to Icons.Outlined.Translate,
            "mention" to Icons.Outlined.AlternateEmail,
            "read" to Icons.Outlined.DoneAll,
            "mark" to Icons.Outlined.BookmarkAdd,
            "rich-text" to FlareRichTextGlyph,
            "attachment" to Icons.Outlined.AttachFile,
            "mark-unread" to Icons.Outlined.MarkChatUnread,
            "archive" to Icons.Outlined.Archive,
            "unarchive" to Icons.Outlined.Unarchive,
            "clear-history" to Icons.Outlined.DeleteSweep,
            "mic-off" to Icons.Outlined.MicOff,
            "camera-off" to Icons.Outlined.VideocamOff,
            "speaker" to Icons.AutoMirrored.Outlined.VolumeUp,
            "speaker-off" to Icons.AutoMirrored.Outlined.VolumeOff,
            "end-call" to Icons.Outlined.CallEnd,
            "switch-camera" to Icons.Outlined.Cameraswitch,
            "screen-share" to Icons.AutoMirrored.Outlined.ScreenShare,
            "play" to Icons.Outlined.PlayArrow,
            "pause" to Icons.Outlined.Pause,
            "expand" to Icons.Outlined.OpenInFull,
            "collapse" to Icons.Outlined.CloseFullscreen,
            "zoom-in" to Icons.Outlined.ZoomIn,
            "zoom-out" to Icons.Outlined.ZoomOut,
            "rotate" to Icons.AutoMirrored.Outlined.RotateRight,
            "group" to Icons.Outlined.Groups,
            "admin" to Icons.Outlined.AdminPanelSettings,
            "remove-member" to Icons.Outlined.PersonRemove,
            "transfer-owner" to Icons.Outlined.Key,
            "silence" to Icons.Outlined.CommentsDisabled,
            "report" to Icons.Outlined.Flag,
            "reports" to Icons.Outlined.Report,
            "chevron-up" to Icons.Outlined.ExpandLess,
            "chevron-left" to Icons.Outlined.ChevronLeft,
            "keyboard" to Icons.Outlined.Keyboard,
            "mini-app" to Icons.Outlined.Apps,
        )
        assertEquals(41, expected.size)
        assertEquals(canonical.subList(59, 100), expected.keys.toList())
        for ((name, glyph) in expected) assertEquals(glyph, flareIconVector(name), name)
    }

    @Test fun conceptsDrawnUnderAnotherNameGotTheirOwn() {
        val expected = mapOf(
            "pin-self" to Icons.Outlined.BookmarkBorder,
            "diagnostics" to Icons.Outlined.BugReport,
            "card" to Icons.Outlined.ContactPage,
            "id" to Icons.Outlined.Tag,
            "join-request" to Icons.Outlined.MoveToInbox,
            "storage" to Icons.Outlined.Storage,
        )
        assertEquals(canonical.drop(100).take(6), expected.keys.toList())
        for ((name, glyph) in expected) assertEquals(glyph, flareIconVector(name), name)
    }

    @Test fun conceptsThatUsedToShareAGlyphNoLongerDo() {
        // Each pair was one glyph with two meanings before the registry named them apart.
        for ((a, b) in listOf(
            "report" to "reports",
            "pin" to "unpin", "reply" to "recall", "logout" to "remove-member", "star" to "transfer-owner",
            "notification" to "silence", "mute" to "silence", "delete" to "clear-history", "phone" to "end-call",
            "language" to "translate", "devices" to "screen-share", "emoji" to "reaction",
            // Each concept below was drawn under the first name, which means something else.
            "pin" to "pin-self", "person" to "card", "info" to "id", "tag" to "id", "person-add" to "join-request",
            "notification" to "join-request", "folder" to "storage", "info" to "diagnostics",
        )) assertTrue(flareIconVector(a) != flareIconVector(b), "$a and $b draw different glyphs")
    }
}
