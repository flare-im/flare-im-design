package com.flare.im.ui

import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Collections
import androidx.compose.material.icons.outlined.Tune
import androidx.compose.material.icons.automirrored.outlined.HelpOutline
import androidx.compose.material.icons.outlined.Sell
import androidx.compose.material.icons.outlined.CloudOff
import androidx.compose.material.icons.outlined.AddComment
import androidx.compose.material.icons.outlined.SentimentSatisfiedAlt
import androidx.compose.material.icons.outlined.FilterList
import androidx.compose.material.icons.outlined.BorderColor
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.Forward
import androidx.compose.material.icons.automirrored.outlined.Label
import androidx.compose.material.icons.automirrored.outlined.Logout
import androidx.compose.material.icons.automirrored.outlined.Reply
import androidx.compose.material.icons.automirrored.outlined.RotateRight
import androidx.compose.material.icons.automirrored.outlined.ScreenShare
import androidx.compose.material.icons.automirrored.outlined.Send
import androidx.compose.material.icons.automirrored.outlined.Undo
import androidx.compose.material.icons.automirrored.outlined.VolumeOff
import androidx.compose.material.icons.automirrored.outlined.VolumeUp
import androidx.compose.material.icons.filled.PushPin
import androidx.compose.material.icons.outlined.AccountBalanceWallet
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.AdminPanelSettings
import androidx.compose.material.icons.outlined.AlternateEmail
import androidx.compose.material.icons.outlined.Apps
import androidx.compose.material.icons.outlined.Storage
import androidx.compose.material.icons.outlined.MoveToInbox
import androidx.compose.material.icons.outlined.Tag
import androidx.compose.material.icons.outlined.ContactPage
import androidx.compose.material.icons.outlined.BugReport
import androidx.compose.material.icons.outlined.BookmarkAdd
import androidx.compose.material.icons.outlined.BookmarkBorder
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.ArrowDownward
import androidx.compose.material.icons.outlined.AttachFile
import androidx.compose.material.icons.outlined.Block
import androidx.compose.material.icons.outlined.CalendarToday
import androidx.compose.material.icons.outlined.Call
import androidx.compose.material.icons.outlined.CallEnd
import androidx.compose.material.icons.outlined.Cameraswitch
import androidx.compose.material.icons.outlined.Campaign
import androidx.compose.material.icons.outlined.ChatBubbleOutline
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Checklist
import androidx.compose.material.icons.outlined.ChevronLeft
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.CloseFullscreen
import androidx.compose.material.icons.outlined.CommentsDisabled
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.DarkMode
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.DeleteSweep
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.Devices
import androidx.compose.material.icons.outlined.DoneAll
import androidx.compose.material.icons.outlined.Download
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.EmojiEmotions
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.ExpandLess
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material.icons.outlined.Explore
import androidx.compose.material.icons.outlined.Extension
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Flag
import androidx.compose.material.icons.outlined.Folder
import androidx.compose.material.icons.outlined.FormatQuote
import androidx.compose.material.icons.outlined.Forum
import androidx.compose.material.icons.outlined.Groups
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.Key
import androidx.compose.material.icons.outlined.Keyboard
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material.icons.outlined.LocationOn
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.MarkChatUnread
import androidx.compose.material.icons.outlined.Merge
import androidx.compose.material.icons.outlined.MicNone
import androidx.compose.material.icons.outlined.MicOff
import androidx.compose.material.icons.outlined.MoreHoriz
import androidx.compose.material.icons.outlined.MyLocation
import androidx.compose.material.icons.outlined.Notifications
import androidx.compose.material.icons.outlined.NotificationsOff
import androidx.compose.material.icons.outlined.OpenInFull
import androidx.compose.material.icons.outlined.Pause
import androidx.compose.material.icons.filled.PeopleOutline
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.PersonAddAlt1
import androidx.compose.material.icons.outlined.PersonRemove
import androidx.compose.material.icons.outlined.PhotoCamera
import androidx.compose.material.icons.outlined.PlayArrow
import androidx.compose.material.icons.outlined.Poll
import androidx.compose.material.icons.outlined.QrCode
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.outlined.FlashlightOn
import androidx.compose.material.icons.outlined.BarChart
import androidx.compose.material.icons.outlined.CardGiftcard
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Remove
import androidx.compose.material.icons.outlined.Report
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material.icons.outlined.Translate
import androidx.compose.material.icons.outlined.Unarchive
import androidx.compose.material.icons.outlined.Videocam
import androidx.compose.material.icons.outlined.VideocamOff
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material.icons.outlined.WarningAmber
import androidx.compose.material.icons.outlined.ZoomIn
import androidx.compose.material.icons.outlined.ZoomOut
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/**
 * `red-packet`: the card's small envelope as a single-colour line glyph on the 24 grid — a 15 x 19.5 body with 2.7
 * corners, a flap curve hanging from the sides (at 0.7 of the flap) to the flap's depth (0.42 of the height) in the
 * middle, and a solid seal of radius 2.6 on its lowest point. Lines are Material's 2 units; the tint colours all of it.
 * Declared before the registry, which reads it while the file initialises.
 */
internal val FlareRedPacketGlyph: ImageVector = run {
    val left = 4.5f
    val right = 19.5f
    val top = 2.25f
    val bottom = 21.75f
    val corner = 2.7f
    val flap = (bottom - top) * 0.42f
    val side = flap * 0.7f
    val sealY = top + flap
    val seal = 2.6f
    ImageVector.Builder(name = "FlareRedPacket", defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f)
        .path(fill = null, stroke = SolidColor(Color.Black), strokeLineWidth = 2f, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round) {
            moveTo(left + corner, top)
            lineTo(right - corner, top)
            arcTo(corner, corner, 0f, false, true, right, top + corner)
            lineTo(right, bottom - corner)
            arcTo(corner, corner, 0f, false, true, right - corner, bottom)
            lineTo(left + corner, bottom)
            arcTo(corner, corner, 0f, false, true, left, bottom - corner)
            lineTo(left, top + corner)
            arcTo(corner, corner, 0f, false, true, left + corner, top)
            close()
            // The flap: a quadratic through (12, sealY), its control as far below that point as the sides are above.
            moveTo(left, top + side)
            quadTo(12f, sealY + (flap - side), right, top + side)
        }
        .path(fill = SolidColor(Color.Black)) {
            moveTo(12f - seal, sealY)
            arcTo(seal, seal, 0f, true, true, 12f + seal, sealY)
            arcTo(seal, seal, 0f, true, true, 12f - seal, sealY)
            close()
        }
        .build()
}

/**
 * `rich-text`: the "T" every kit draws for the format key — Lucide's `Type` on the 24 grid: a bar across the top from
 * 4 to 20 whose ends turn down to 7 over corners of 1, a stem from 4 to 20 down the middle and a foot from 9 to 15.
 * Material's TextFormat (an underlined A) is not the letter the other kits show. Lines are Material's 2 units, as the
 * red packet's are. Declared before the registry, which reads it while the file initialises.
 */
internal val FlareRichTextGlyph: ImageVector =
    ImageVector.Builder(name = "FlareRichText", defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f)
        .path(fill = null, stroke = SolidColor(Color.Black), strokeLineWidth = 2f, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round) {
            moveTo(12f, 4f)
            verticalLineTo(20f)
            moveTo(4f, 7f)
            verticalLineTo(5f)
            arcTo(1f, 1f, 0f, false, true, 5f, 4f)
            horizontalLineTo(19f)
            arcTo(1f, 1f, 0f, false, true, 20f, 5f)
            verticalLineTo(7f)
            moveTo(9f, 20f)
            horizontalLineTo(15f)
        }
        .build()

/** Material edit_square from Flutter's icon registry. Compose's icon set omits this glyph. */
internal val FlareEditSquareGlyph = ImageVector.Builder("FlareEditSquare", 24.dp, 24.dp, 24f, 24f)
    .addPath(
        pathData = PathParser().parsePathString(
            "M7 17V10L14 3H5C3.9 3 3 3.9 3 5V19C3 20.1 3.9 21 5 21H19C20.1 21 21 20.1 21 19V10L14 17Z" +
                "M9 15H13.22L20.44 7.78 16.22 3.56 9 10.78Z" +
                "M22.92 2.48L21.52 1.08C20.72 .28 19.45 .28 18.66 1.08L17.63 2.16 21.84 6.38 22.92 5.3C23.72 4.55 23.72 3.28 22.92 2.48Z",
        ).toNodes(),
        fill = SolidColor(Color.Black),
    ).build()

private fun outlineGlyph(name: String, path: String, width: Float = 1.85f) =
    ImageVector.Builder(name, FlareSizes.iconSizeMd, FlareSizes.iconSizeMd, 24f, 24f)
        .addPath(
            pathData = PathParser().parsePathString(path).toNodes(),
            stroke = SolidColor(Color.Black), strokeLineWidth = width,
            strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round,
        ).build()

private const val personOutline = "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M5 7a4 4 0 1 0 8 0a4 4 0 1 0-8 0"
private val menuOutlines by lazy {
    mapOf(
        "comment" to outlineGlyph("FlareMenuComment",
            "M2.992 16.342a2 2 0 0 1 .094 1.167l-1.065 3.29a1 1 0 0 0 1.236 1.168l3.413-.998a2 2 0 0 1 1.099.092a10 10 0 1 0-4.777-4.719"),
        "person-add" to outlineGlyph("FlareMenuPersonAdd", personOutline + "M19 8v6M16 11h6"),
        "people" to outlineGlyph("FlareMenuPeople", personOutline + "M16 3.128a4 4 0 0 1 0 7.744M22 21v-2a4 4 0 0 0-3-3.87"),
        "scan" to outlineGlyph("FlareMenuScan",
            "M3 7V5a2 2 0 0 1 2-2h2M17 3h2a2 2 0 0 1 2 2v2M21 17v2a2 2 0 0 1-2 2h-2M7 21H5a2 2 0 0 1-2-2v-2M7 12h10"),
    )
}

internal fun quickMenuIcon(name: String): ImageVector = menuOutlines[name] ?: flareActionIcon(name)

/** Flutter's composer uses the Web resize paths. Calls retain the registry's Material glyphs. */
private val composerOutlines by lazy {
    mapOf(
        "expand" to outlineGlyph("FlareComposerExpand", "M14 4H20V10M20 4L13 11M4 14V20H10M4 20L11 13", 1.7f),
        "collapse" to outlineGlyph("FlareComposerCollapse", "M20 9H15V4M15 9L21 3M4 15H9V20M9 15L3 21", 1.7f),
    )
}

internal fun composerToolIcon(name: String): ImageVector = composerOutlines[name] ?: flareIconVector(name)

/** The rail uses a heavier version of the add glyph inside its small solid disc. */
private val railAddGlyph = ImageVector.Builder("FlareRailAdd", 24.dp, 24.dp, 24f, 24f)
    .path(stroke = SolidColor(Color.Black), strokeLineWidth = 2.25f, strokeLineCap = StrokeCap.Round) {
        moveTo(5f, 12f)
        horizontalLineTo(19f)
        moveTo(12f, 5f)
        verticalLineTo(19f)
    }.build()

@Composable
internal fun RailAddIcon() {
    Icon(railAddGlyph, null, Modifier.size(FlareSizes.iconSizeMd), Color.White)
}

/** The pin leans towards the trailing edge, with a separate needle below its shoulder. */
internal val FlarePinGlyph: ImageVector =
    ImageVector.Builder("FlarePin", 24.dp, 24.dp, 24f, 24f)
        .path(stroke = SolidColor(Color.Black), strokeLineWidth = 2f, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round) {
            moveTo(14f, 3f)
            lineTo(21f, 10f)
            lineTo(18f, 11f)
            lineTo(14f, 15f)
            lineTo(13f, 20f)
            lineTo(4f, 11f)
            lineTo(9f, 10f)
            lineTo(13f, 6f)
            close()
            moveTo(8.5f, 15.5f)
            lineTo(3f, 21f)
        }.build()

/**
 * Cross-platform icon-library composable. Maps a fixed set of 128 semantic
 * names to the closest Material [ImageVector]s so every Flare platform can
 * share one naming contract. Outlined where Material has an outlined glyph;
 * the auto-mirrored variant wherever Material ships one, so the glyph follows
 * the layout direction and no deprecated vector is referenced.
 */
private val flareIconMap: Map<String, ImageVector> = mapOf(
    "search" to Icons.Rounded.Search,
    "scan" to Icons.Filled.QrCodeScanner,
    "flashlight" to Icons.Outlined.FlashlightOn,
    "send" to Icons.AutoMirrored.Outlined.Send,
    "more" to Icons.Outlined.MoreHoriz,
    "back" to Icons.AutoMirrored.Outlined.ArrowBack,
    "close" to Icons.Outlined.Close,
    "check" to Icons.Outlined.Check,
    "add" to Icons.Outlined.Add,
    "remove" to Icons.Outlined.Remove,
    "edit" to Icons.Outlined.Edit,
    "delete" to Icons.Outlined.Delete,
    "heart" to Icons.Outlined.FavoriteBorder,
    "comment" to Icons.Outlined.ChatBubbleOutline,
    "chats" to Icons.Outlined.Forum,
    "moments" to Icons.Outlined.Explore,
    "share" to Icons.Outlined.Share,
    "camera" to Icons.Outlined.PhotoCamera,
    "image" to Icons.Outlined.Image,
    "location" to Icons.Outlined.LocationOn,
    "mic" to Icons.Outlined.MicNone,
    "phone" to Icons.Outlined.Call,
    "video" to Icons.Outlined.Videocam,
    "settings" to Icons.Outlined.Settings,
    "person" to Icons.Outlined.Person,
    "people" to Icons.Filled.PeopleOutline,
    "person-add" to Icons.Outlined.PersonAddAlt1,
    "star" to Icons.Outlined.StarBorder,
    "download" to Icons.Outlined.Download,
    "link" to Icons.Outlined.Link,
    "emoji" to Icons.Outlined.EmojiEmotions,
    "file" to Icons.Outlined.Description,
    "folder" to Icons.Outlined.Folder,
    "notification" to Icons.Outlined.Notifications,
    "mute" to Icons.Outlined.NotificationsOff,
    "copy" to Icons.Outlined.ContentCopy,
    "forward" to Icons.AutoMirrored.Outlined.Forward,
    "reply" to Icons.AutoMirrored.Outlined.Reply,
    "refresh" to Icons.Outlined.Refresh,
    "chevron-down" to Icons.Outlined.ExpandMore,
    "chevron-right" to Icons.Outlined.ChevronRight,
    "arrow-down" to Icons.Outlined.ArrowDownward,
    "warning" to Icons.Outlined.WarningAmber,
    "info" to Icons.Outlined.Info,
    "success" to Icons.Outlined.CheckCircle,
    "error" to Icons.Outlined.ErrorOutline,
    "calendar" to Icons.Outlined.CalendarToday,
    "clock" to Icons.Outlined.Schedule,
    "eye" to Icons.Outlined.Visibility,
    "eye-off" to Icons.Outlined.VisibilityOff,
    "lock" to Icons.Outlined.Lock,
    "qr" to Icons.Outlined.QrCode,
    "block" to Icons.Outlined.Block,
    "tag" to Icons.AutoMirrored.Outlined.Label,
    "announcement" to Icons.Outlined.Campaign,
    "theme" to Icons.Outlined.DarkMode,
    "language" to Icons.Outlined.Language,
    "devices" to Icons.Outlined.Devices,
    "logout" to Icons.AutoMirrored.Outlined.Logout,
    "pin" to FlarePinGlyph,
    "poll" to Icons.Outlined.Poll,
    "recall" to Icons.AutoMirrored.Outlined.Undo,
    // Material has no slashed pin; the filled pin reads as "pinned — tap to release".
    "unpin" to Icons.Filled.PushPin,
    "merge-forward" to Icons.Outlined.Merge,
    "multi-select" to Icons.Outlined.Checklist,
    "quote" to Icons.Outlined.FormatQuote,
    "reaction" to Icons.Outlined.SentimentSatisfiedAlt,
    "translate" to Icons.Outlined.Translate,
    "mention" to Icons.Outlined.AlternateEmail,
    "read" to Icons.Outlined.DoneAll,
    "mark" to Icons.Outlined.BookmarkAdd,
    // The kit's own "T", the same letter as the other kits; Material's TextFormat is an underlined A.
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
    // Round 9: concepts every kit drew under a name that meant something else.
    "pin-self" to Icons.Outlined.BookmarkBorder,
    "diagnostics" to Icons.Outlined.BugReport,
    "card" to Icons.Outlined.ContactPage,
    "id" to Icons.Outlined.Tag,
    "join-request" to Icons.Outlined.MoveToInbox,
    "storage" to Icons.Outlined.Storage,
    // Material has no red packet; the kit draws its own line glyph.
    "red-packet" to FlareRedPacketGlyph,
    // The generic plugin glyph: a "+" tile whose icon is not a registry name draws it.
    "plugin" to Icons.Outlined.Extension,
    // The location picker's "use current location" key: a crosshair, not the map pin `location` draws.
    "locate" to Icons.Outlined.MyLocation,
    // The 我 page's wallet entry (the red packet plugin's account-entry).
    "wallet" to Icons.Outlined.AccountBalanceWallet,
    "chart" to Icons.Outlined.BarChart,
    "gift" to Icons.Outlined.CardGiftcard,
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

/** The 128 semantic icon names, in canonical order (the order of the Vue registry). */
val flareIconNames: List<String> = listOf(
    "search", "send", "more", "back", "close", "check", "add", "remove",
    "edit", "delete", "heart", "comment", "chats", "moments", "share", "camera",
    "image", "location", "mic", "phone", "video", "settings", "person",
    "people", "person-add", "star", "download", "link", "emoji",
    "file", "folder", "notification", "mute", "copy", "forward", "reply",
    "refresh", "chevron-down", "chevron-right", "arrow-down", "warning",
    "info", "success", "error", "calendar", "clock", "eye", "eye-off",
    "lock", "qr", "block", "tag", "announcement",
    "theme", "language", "devices", "logout",
    "pin", "poll",
    "recall", "unpin", "merge-forward", "multi-select", "quote", "reaction",
    "translate", "mention", "read", "mark", "rich-text", "attachment",
    "mark-unread", "archive", "unarchive", "clear-history",
    "mic-off", "camera-off", "speaker", "speaker-off", "end-call",
    "switch-camera", "screen-share", "play", "pause", "expand", "collapse",
    "zoom-in", "zoom-out", "rotate",
    "group", "admin", "remove-member", "transfer-owner", "silence", "report", "reports",
    "chevron-up", "chevron-left", "keyboard", "mini-app",
    "pin-self", "diagnostics", "card", "id", "join-request", "storage",
    "red-packet", "plugin", "locate", "wallet", "scan", "flashlight", "chart", "gift",
    "images", "key", "sliders", "help", "tags", "compose", "cloud-off", "message-circle-plus",
    "globe", "flag", "user-round", "smile", "list-filter", "pencil-line",
)

/** The glyph a name outside the registry draws: the neutral extension glyph, never a question mark or a blank. */
const val FLARE_ICON_FALLBACK = "plugin"

/**
 * A registry name for an icon name that came in as data (a plugin, the SDK, host configuration): the name trimmed when
 * the registry has it, [FLARE_ICON_FALLBACK] for any other name (reported once in the log), null for none.
 */
fun flareIconNameOrFallback(name: String?): String? {
    val trimmed = name?.trim().orEmpty()
    if (trimmed.isEmpty()) return null
    if (trimmed in flareIconMap) return trimmed
    warnUnknownIconName(trimmed)
    return FLARE_ICON_FALLBACK
}

/**
 * Resolve a semantic icon [name] to a Material [ImageVector]; a name the registry does not have draws the shared
 * fallback glyph (`plugin`, as on every kit) — visible, never blank, never the word itself — and is reported once in
 * the log so the typo is findable. A component never crashes over an icon name.
 */
fun flareIconVector(name: String): ImageVector =
    flareIconMap[name.trim()] ?: flareIconMap.getValue(flareIconNameOrFallback(name) ?: FLARE_ICON_FALLBACK)

/** Names already reported: one line per typo, not one per frame. */
private val reportedUnknownIconNames = java.util.Collections.synchronizedSet(HashSet<String>())

private fun warnUnknownIconName(name: String) {
    if (!reportedUnknownIconNames.add(name)) return
    // On a JVM without the Android framework (unit tests) there is nothing to log to, and a missing
    // logger must not fail a render.
    runCatching {
        android.util.Log.w("FlareIcon", "unknown icon name \"$name\": drawing the fallback glyph (see docs/ICON-LIBRARY.md for the ${flareIconNames.size} names)")
    }
}

/** The glyph for a semantic icon [name], or null when the library does not know the name. */
internal fun flareIconVectorOrNull(name: String): ImageVector? = flareIconMap[name]

/** Render a Flare semantic icon by [name]. */
@Composable
fun FlareIcon(name: String, size: Dp = 20.dp, tint: Color? = null, contentDescription: String? = null) {
    // Decorative by default: an icon inside an already-described control must not
    // announce its own id ("close", "devices") on top of that description. Pass
    // [contentDescription] only when the icon itself is the content.
    Icon(
        imageVector = flareIconVector(name),
        contentDescription = contentDescription,
        tint = tint ?: flareColors().textSecondary,
        modifier = Modifier.size(size),
    )
}
