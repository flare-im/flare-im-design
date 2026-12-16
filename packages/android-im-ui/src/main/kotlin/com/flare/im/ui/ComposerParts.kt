package com.flare.im.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * Hold-to-talk voice button (语音) — a composable composer part. Press and hold
 * to record, release to send; the host owns recording via the callbacks.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun FlareVoiceHoldButton(
    label: String? = null,
    recordingLabel: String? = null,
    cancelLabel: String? = null,
    cancelThreshold: Float = 80f,
    onStart: (() -> Unit)? = null,
    onEnd: (() -> Unit)? = null,
    onCancel: (() -> Unit)? = null,
) {
    val strings = flareStrings()
    val label = label ?: strings.voiceHoldButtonLabel
    val recordingLabel = recordingLabel ?: strings.voiceHoldButtonRecording
    val cancelLabel = cancelLabel ?: strings.voiceHoldButtonCancel
    val colors = flareColors()
    var pressing by remember { mutableStateOf(false) }
    var willCancel by remember { mutableStateOf(false) }
    val haptics = LocalHapticFeedback.current
    val bg = if (!pressing) colors.bgSecondary else if (willCancel) colors.error else colors.primary
    Box(
        Modifier.fillMaxWidth().height(FlareSizes.componentComposerActionHeight)
            .clip(RoundedCornerShape(FlareSizes.radiusXl))
            .background(bg)
            .pointerInput(cancelThreshold) {
                val cancelPx = cancelThreshold * density
                awaitEachGesture {
                    val down = awaitFirstDown()
                    pressing = true
                    willCancel = false
                    onStart?.invoke()
                    var cancelled = false
                    while (true) {
                        val event = awaitPointerEvent()
                        val change = event.changes.firstOrNull { it.id == down.id } ?: break
                        // Sliding up past the threshold from the press origin arms cancel.
                        val c = (change.position.y - down.position.y) < -cancelPx
                        // Sliding past the line changes what letting go means, so it is felt as well as seen.
                        if (flareHapticCrossed(willCancel, c)) haptics.flareHapticTick()
                        if (c != willCancel) willCancel = c
                        cancelled = c
                        if (!change.pressed) break
                    }
                    pressing = false
                    willCancel = false
                    if (cancelled) onCancel?.invoke() else onEnd?.invoke()
                }
            },
        contentAlignment = Alignment.Center,
    ) {
        Text(
            if (!pressing) label else if (willCancel) cancelLabel else recordingLabel,
            color = if (pressing) Color.White else colors.textSecondary,
            fontSize = FlareSizes.fontSizeLg.value.sp,
            fontWeight = FontWeight.Medium,
        )
    }
}

/** How [FlareComposerActionPanel] lays out: a phone pages the grid sideways, a desktop shows at most `rows` rows and scrolls the rest. */
enum class FlareComposerPanelFormFactor { Mobile, Desktop }

internal const val composerPanelColumns = 4
internal fun FlareComposerPanelFormFactor.defaultRows(): Int =
    if (this == FlareComposerPanelFormFactor.Mobile) 2 else 3

/** Height of one row of "+" tiles. */
val FlareComposerPanelRowHeight = 81.dp

/** The pages of a "+" grid on a phone: [rows] × [columns] tiles each, in order. */
fun <T> composerPanelPages(actions: List<T>, rows: Int, columns: Int): List<List<T>> = actions.chunked(rows * columns)

/** The page a reader stays on when the list changes: the same one, clamped when pages go away. */
fun composerPanelPage(current: Int, pages: Int): Int = current.coerceIn(0, (pages - 1).coerceAtLeast(0))

/**
 * The composer's attachment grid, shown below the editor on phones and in an anchored panel on wide screens.
 * The enclosing composer owns initial focus, dismissal and the return to its trigger.
 * Arrow keys move between enabled tiles and Enter activates the same action as tapping.
 *
 * Items are ordered by `order`, then by position. On a phone ([formFactor] Mobile) the grid pages sideways,
 * [rows] × [columns] per page, with page dots; on a desktop it shows at most [rows] rows and scrolls. A new list keeps
 * the page the reader is on (clamped when pages go away); a tile that appears fades in (150 ms, none with reduced
 * motion). While [loading] (the plugin items are still being read) skeleton tiles stand where they will go, so the
 * panel opens at once (4.1 of docs/plugin-experience.md).
 */
@Composable
fun FlareComposerActionPanel(
    actions: List<FlareComposerAction>? = null,
    capabilities: FlareComposerCapabilities = FlareComposerCapabilities(),
    columns: Int = composerPanelColumns,
    formFactor: FlareComposerPanelFormFactor = FlareComposerPanelFormFactor.Mobile,
    /** Rows per page on a phone (default 2), most rows shown on a desktop (default 3). */
    rows: Int? = null,
    onAction: ((FlareComposerAction) -> Unit)? = null,
    loading: Boolean = false,
) {
    val resolvedActions = resolveComposerActions(defaultComposerActions(), capabilities, actions)
    ComposerActionGrid(resolvedActions, formFactor, loading, onAction, onDismiss = null, columns = columns, rows = rows)
}

/** The composer already resolved these actions when deciding whether to show its trigger. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun ComposerActionGrid(
    resolvedActions: List<FlareComposerAction>,
    formFactor: FlareComposerPanelFormFactor,
    loading: Boolean,
    onAction: ((FlareComposerAction) -> Unit)?,
    onDismiss: (() -> Unit)?,
    columns: Int = composerPanelColumns,
    rows: Int? = null,
) {
    val filters = composerHasFilters(resolvedActions)
    var group by remember(filters) { mutableStateOf("all") }
    val visible = composerFilteredActions(resolvedActions, group)
    val strings = flareStrings()
    val colors = flareColors()
    Column(Modifier.fillMaxWidth().background(colors.bgPrimary).padding(FlareSizes.spacing2sm)) {
        if (flareCompactOverlays()) {
            Spacer(Modifier.fillMaxWidth().height(1.dp).semantics {
                contentDescription = strings.composerToolsTitle
                heading()
            })
        } else Text(
            strings.composerToolsTitle, color = colors.textSecondary, fontSize = FlareTextRoles.Section.fontSize,
            fontWeight = FlareTextRoles.Section.fontWeight,
            lineHeight = FlareTextRoles.Section.fontSize * FlareTextRoles.Section.lineHeight,
            modifier = Modifier.semantics { heading() }.padding(
                start = FlareSizes.spacing2xs, end = FlareSizes.spacing2xs,
                top = FlareSizes.spacingXs, bottom = FlareSizes.spacingSm,
            ),
        )
        if (filters) FilterTabs(
            options = listOf(
                FlareFilterTabOption("all", strings.composerFilterAll),
                FlareFilterTabOption("attachments", strings.composerFilterAttachments),
                FlareFilterTabOption("interactions", strings.composerFilterInteractions),
            ),
            selected = group,
            onSelect = { group = it },
        )
        key(filters, group) {
            ComposerActionPages(visible, formFactor, loading && group == "all", onAction, onDismiss, columns, rows)
        }
    }
}

internal fun composerHasFilters(actions: List<FlareComposerAction>) =
    actions.any { it.group == "attachments" } && actions.any { it.group == "interactions" }

internal fun composerFilteredActions(actions: List<FlareComposerAction>, group: String) =
    if (group == "all" || !composerHasFilters(actions)) actions else actions.filter { it.group == group }

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ComposerActionPages(
    resolvedActions: List<FlareComposerAction>,
    formFactor: FlareComposerPanelFormFactor,
    loading: Boolean,
    onAction: ((FlareComposerAction) -> Unit)?,
    onDismiss: (() -> Unit)?,
    columns: Int,
    rows: Int?,
) {
    val colors = flareColors()
    val reducedMotion = flareReducedMotion()
    val paged = formFactor == FlareComposerPanelFormFactor.Mobile
    val rowCount = (rows ?: formFactor.defaultRows()).coerceAtLeast(1)
    val gridHeight = FlareComposerPanelRowHeight * rowCount + FlareSizes.spacing2sm * (rowCount - 1)
    // Skeletons occupy layout slots only. The keyboard follows the same resolved actions as a tap.
    val placeholders = if (loading) columns else 0
    val shownItems: List<FlareComposerAction?> = resolvedActions + List(placeholders) { null }
    val pages = if (paged) composerPanelPages(shownItems, rowCount, columns) else emptyList()
    val pageCount = pages.size
    val actionIds = resolvedActions.map { it.id }
    val pager = if (paged) key(actionIds) { rememberPagerState { pageCount } } else null
    val keyboard = composerPanelKeyboard(resolvedActions, columns, rowCount, pager, pageCount, onAction, onDismiss)
    // Ids drawn so far: a tile not among them fades in. The first frame draws without a fade.
    val seen = remember { mutableSetOf<String>() }
    val drawn = remember { booleanArrayOf(false) }
    val fresh = if (drawn[0]) actionIds.filterNot { it in seen }.toSet() else emptySet()
    SideEffect {
        seen.clear()
        seen.addAll(actionIds)
        drawn[0] = true
    }
    Column(Modifier.fillMaxWidth().then(keyboard.panel)) {
        val grid = Modifier.fillMaxWidth()
        if (pager != null) {
            HorizontalPager(pager, grid.height(gridHeight), verticalAlignment = Alignment.Top) { index ->
                ComposerPanelGrid(pages.getOrNull(index).orEmpty(), columns, keyboard, fresh, reducedMotion, onAction)
            }
            if (pages.size > 1) {
                val current = composerPanelPage(pager.currentPage, pages.size)
                // The pager carries paging for TalkBack; the dots only show where the reader is.
                Row(
                    Modifier.fillMaxWidth().padding(top = FlareSizes.spacingSm).clearAndSetSemantics {},
                    horizontalArrangement = Arrangement.Center,
                ) {
                    repeat(pages.size) { index ->
                        val width by animateDpAsState(if (index == current) 12.dp else 5.dp, tween(if (reducedMotion) 0 else FlareMotion.fast), label = "dot")
                        Box(
                            Modifier.padding(horizontal = FlareSizes.spacing3xs).size(width, 5.dp).clip(RoundedCornerShape(FlareSizes.radiusFull))
                                .background(if (index == current) colors.primary else colors.borderPrimary),
                        )
                    }
                }
            }
        } else {
            Box(grid.heightIn(max = gridHeight).verticalScroll(key(actionIds) { rememberScrollState() })) {
                ComposerPanelGrid(shownItems, columns, keyboard, fresh, reducedMotion, onAction)
            }
        }
    }
}

@Composable
private fun ComposerPanelGrid(
    items: List<FlareComposerAction?>,
    columns: Int,
    keyboard: ComposerPanelKeyboard,
    fresh: Set<String>,
    reducedMotion: Boolean,
    onAction: ((FlareComposerAction) -> Unit)?,
) {
    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm)) {
        items.chunked(columns).forEach { row ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                row.forEachIndexed { index, action ->
                    key(action?.id ?: index) {
                        ComposerPanelTile(action, keyboard, action != null && action.id in fresh, reducedMotion, Modifier.weight(1f), onAction)
                    }
                }
                repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun ComposerPanelTile(
    action: FlareComposerAction?,
    keyboard: ComposerPanelKeyboard,
    fresh: Boolean,
    reducedMotion: Boolean,
    modifier: Modifier,
    onAction: ((FlareComposerAction) -> Unit)?,
) {
    if (action == null) {
        Box(modifier.height(FlareComposerPanelRowHeight).clearAndSetSemantics {}, contentAlignment = Alignment.TopCenter) {
            Box(Modifier.size(FlareSizes.componentActionTileSize)) { Skeleton(SkeletonVariant.Tile, still = reducedMotion) }
        }
        return
    }
    val colors = flareColors()
    val label = action.resolvedLabel(flareStrings())
    val shown = remember { MutableTransitionState(!fresh || reducedMotion).apply { targetState = true } }
    val keyboardMode = LocalInputModeManager.current.inputMode == InputMode.Keyboard
    var focused by remember { mutableStateOf(false) }
    AnimatedVisibility(shown, modifier, enter = fadeIn(tween(FlareMotion.fast)), exit = ExitTransition.None) {
        Column(
            Modifier.fillMaxWidth().height(FlareComposerPanelRowHeight)
                .flareDimmed(if (action.enabled) 1f else FlareOpacity.disabled)
                .onFocusChanged { focused = it.isFocused }
                .then(keyboard.tile(action.id))
                .semantics {
                    contentDescription = action.accessibilityLabel ?: label
                    if (!action.enabled) action.disabledReason?.let { stateDescription = it }
                }
                .clip(RoundedCornerShape(FlareSizes.radiusLg))
                .clickable(enabled = action.enabled, role = Role.Button) { onAction?.invoke(action) }
                .padding(horizontal = 3.dp, vertical = FlareSizes.spacing2xs),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(5.dp),
        ) {
            val ring = if (focused && keyboardMode) Modifier.border(
                FlareSizes.componentFocusRingWidth, colors.borderSelected, RoundedCornerShape(FlareSizes.radiusLg),
            ) else Modifier
            Box(ring) {
                FlareIconTile(
                    icon = action.resolvedIcon,
                    size = FlareSizes.componentActionTileSize, glyphSize = FlareSizes.iconSizeLg,
                )
            }
            Text(
                label, color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.Medium,
                lineHeight = FlareSizes.fontSizeMd * 1.3f, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

/**
 * As Flutter: a phone key is the composer action square and the hold-to-talk mic the full touch target; a desktop key
 * follows the tool row.
 */
internal fun Modifier.composerKeySize(compact: Boolean, hold: Boolean = false): Modifier =
    if (compact && hold) size(FlareSizes.touchTarget)
    else if (compact) size(FlareSizes.componentComposerActionWidth)
    else size(FlareSizes.componentComposerToolbarIcon, FlareSizes.controlHeightMd)

/** The visible status line doubles as the reason announced on affected controls. */
internal fun Modifier.composerDisabledReason(reason: String?): Modifier =
    if (reason.isNullOrBlank()) this else semantics { stateDescription = reason }

/**
 * Send — a paper plane, and nothing else.
 *
 * It used to be a filled brand disc with a white glyph inside. Sending is the
 * same kind of act as every other key in the tool row — one tap, one outcome —
 * so it is drawn the same way, and only colour says which one sends: the brand
 * at rest against the row, faded while there is nothing to send. That is also
 * what [Composer]'s own send key does, and the two must not drift. [label] names it for assistive technology
 * (发送 by default; 保存编辑 while a message is being edited).
 */
@Composable
fun FlareComposerSendButton(
    active: Boolean,
    label: String? = null,
    disabledReason: String? = null,
    onSend: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val compact = flareCompactOverlays()
    Box(
        Modifier.composerKeySize(compact)
            .composerDisabledReason(disabledReason.takeUnless { active })
            .clickable(enabled = active) { onSend?.invoke() },
        contentAlignment = Alignment.Center,
    ) {
        FlareIcon(
            "send", controlIconSize(compact),
            contentDescription = label ?: flareStrings().send,
            tint = colors.primaryText.copy(alpha = if (active) 1f else FlareOpacity.sendDisabled),
        )
    }
}

/**
 * Reply strip (回复条) — a composable composer part shown above the input when
 * replying. Left brand rail + sender / summary + cancel.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun FlareComposerReplyStrip(
    senderName: String,
    summary: String,
    label: String? = null,
    onCancel: (() -> Unit)? = null,
) {
    val strings = flareStrings()
    val heading = label ?: strings.composerReplyStripLabel
    ReplyStrip(
        heading = if (senderName.isBlank()) heading else "$heading $senderName",
        summary = summary,
        cancelLabel = strings.cancelReply,
        colors = flareColors(),
        onCancel = onCancel,
    )
}
