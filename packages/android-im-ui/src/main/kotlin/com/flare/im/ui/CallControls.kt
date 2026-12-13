package com.flare.im.ui

import android.view.KeyEvent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isAltPressed
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.isMetaPressed
import androidx.compose.ui.input.key.isShiftPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.nativeKeyCode
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerEventType
import androidx.compose.ui.input.pointer.isSecondaryPressed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.PopupPositionProvider

/** Audio vs video call — spec union `'audio' | 'video'`. */
enum class FlareCallMode { Audio, Video }

/**
 * The keys of a [CallControls] bar, in reading order: the row above (camera and flip on a phone's video call, or
 * switch to video in an audio call when the host can start video, then add member), then microphone, hang up and
 * speaker. Microphone, camera and speaker are switches whose state is the device's (on = capturing, or playing out
 * loud) and whose glyph follows it; with [speakerPicker] the speaker is a button that opens the speaker list. Flip,
 * switch to video, add member and hang up are buttons. Hang up draws the end-call glyph, never a rotated handset.
 */
internal fun callControlKeys(
    strings: FlareStrings,
    muted: Boolean,
    cameraOn: Boolean,
    speakerOn: Boolean,
    mode: FlareCallMode,
    canAddMember: Boolean,
    canStartVideo: Boolean = false,
    /** A phone's bar: only it flips the camera (§3.3, as Vue and Flutter); a wide window has no flip. */
    phone: Boolean = true,
    speakerPicker: Boolean = false,
): List<FlareIconControlSpec> = buildList {
    if (mode == FlareCallMode.Video) {
        add(FlareIconControlSpec("camera", if (cameraOn) "video" else "camera-off", strings.camera, checked = cameraOn))
        if (phone) add(FlareIconControlSpec("flipCamera", "switch-camera", strings.flipCamera))
    } else if (canStartVideo) {
        add(FlareIconControlSpec("startVideo", "video", strings.callSwitchToVideo))
    }
    if (canAddMember) add(FlareIconControlSpec("addMember", "person-add", strings.addMember))
    add(FlareIconControlSpec("microphone", if (muted) "mic-off" else "mic", strings.microphone, checked = !muted))
    add(FlareIconControlSpec("hangUp", "end-call", strings.hangUp))
    add(FlareIconControlSpec("speaker", if (speakerPicker || speakerOn) "speaker" else "speaker-off", strings.speaker,
        checked = if (speakerPicker) null else speakerOn))
}

/** The keys of the bottom row; the others stand in the centred row above it. */
internal val callBottomRowKeys = setOf("microphone", "hangUp", "speaker")

/** A bottom-row column: a third of the bar, at most three discs wide (3.3). */
internal fun callControlColumn(barWidth: Dp): Dp = minOf(barWidth / 3, FlareSizes.componentCallControlSize * 3)

/**
 * 3.6: a device list stands [gap] above its key, centred on it and kept [margin] inside the window; when the room
 * above is too short it drops below the key.
 */
internal class CallDeviceListPosition(private val gap: Int, private val margin: Int) : PopupPositionProvider {
    override fun calculatePosition(anchorBounds: IntRect, windowSize: IntSize, layoutDirection: LayoutDirection, popupContentSize: IntSize): IntOffset {
        fun fit(start: Int, room: Int): Int {
            val edge = minOf(margin, room.coerceAtLeast(0) / 2)
            return start.coerceIn(edge, maxOf(edge, room - edge))
        }
        val x = fit(anchorBounds.center.x - popupContentSize.width / 2, windowSize.width - popupContentSize.width)
        val above = anchorBounds.top - gap - popupContentSize.height
        val below = anchorBounds.bottom + gap
        val room = windowSize.height - popupContentSize.height
        val preferAbove = above >= margin || (below > room - margin && anchorBounds.center.y >= windowSize.height / 2)
        return IntOffset(x, fit(if (preferAbove) above else below, room))
    }
}

/**
 * 3.3 keyboard on a tablet's hardware keyboard: M the microphone, V the camera, Ctrl/⌘+Shift+H hang up (never a
 * single key, so a stray press does not end the call). The key id it runs, or null.
 */
internal fun callControlShortcut(keyCode: Int, ctrl: Boolean, shift: Boolean, meta: Boolean, alt: Boolean): String? = when {
    keyCode == KeyEvent.KEYCODE_H && (ctrl || meta) && shift && !alt -> "hangUp"
    ctrl || meta || alt || shift -> null
    keyCode == KeyEvent.KEYCODE_M -> "microphone"
    keyCode == KeyEvent.KEYCODE_V -> "camera"
    else -> null
}

/**
 * Call control bar — mute, camera, speaker, flip, hang up (adapts to audio/video). Spec: Call/CallControls
 * (`CallControls`), 3.3 and 3.6 of docs/plugin-experience.md.
 *
 * Round keys of `component.callControlSize` on `colors.call.control` (on: `colors.call.controlActive` with the
 * `onControlActive` glyph), their caption under them; switches are switches for TalkBack ("microphone, off").
 * Microphone, hang up (`colors.call.hangup`, the same size) and speaker split the bottom row in three equal columns, a
 * third of the bar and at most three discs wide each, so the device in use reads in full under its key. Camera, flip
 * (phone video), switch to video and add member stand in a centred row above that never wraps, `spacing.lg` apart on
 * a phone and `spacing.2xl` in a wide window, which also takes M / V / Ctrl+Shift+H from a hardware keyboard.
 *
 * A long press (or a right click) on the microphone or speaker key opens that key's own list, anchored above it:
 * [devices] draws the list for the kind it is given and calls `close` once a device is chosen; without it the keys
 * have no lists. With [speakerPicker] (a headset to route to) a tap on the speaker opens its list too.
 * [microphoneName] and [speakerName], the devices in use, caption their keys. [onAddMember] and [onStartVideo] draw
 * their keys only when the host passes them. [disabled] (no media session yet) holds every key but hang up at
 * `opacity.disabled`, still named and stateful for TalkBack; without [onHangup] (an ended call) hang up is held too.
 */
@Composable
fun CallControls(
    muted: Boolean = false,
    cameraOn: Boolean = true,
    speakerOn: Boolean = false,
    mode: FlareCallMode = FlareCallMode.Video,
    onToggleMute: (() -> Unit)? = null,
    onToggleCamera: (() -> Unit)? = null,
    onToggleSpeaker: (() -> Unit)? = null,
    onSwitchCamera: (() -> Unit)? = null,
    onHangup: (() -> Unit)? = null,
    onAddMember: (() -> Unit)? = null,
    onStartVideo: (() -> Unit)? = null,
    disabled: Boolean = false,
    speakerPicker: Boolean = false,
    microphoneName: String? = null,
    speakerName: String? = null,
    devices: (@Composable (kind: FlareCallDeviceKind, close: () -> Unit) -> Unit)? = null,
) {
    val strings = flareStrings()
    val wide = !flareCompactOverlays()
    val keys = callControlKeys(strings, muted, cameraOn, speakerOn, mode, canAddMember = onAddMember != null,
        canStartVideo = onStartVideo != null, phone = !wide, speakerPicker = speakerPicker)
    val (bottom, above) = keys.partition { it.id in callBottomRowKeys }
    val gap = if (wide) FlareSizes.spacing2xl else FlareSizes.spacingLg
    val size = FlareSizes.componentCallControlSize
    var open by remember(disabled, devices != null) { mutableStateOf<FlareCallDeviceKind?>(null) }
    val openList = { kind: FlareCallDeviceKind -> if (devices != null && !disabled) open = kind }
    // A device key with its list, anchored on the key while it is open.
    val deviceKey: @Composable (FlareIconControlSpec, FlareCallDeviceKind, Boolean, (() -> Unit)?, String?) -> Unit =
        { key, kind, highlighted, onClick, caption ->
            CallKey(key, highlighted, onClick, disabled, caption = caption,
                onList = if (devices != null && !disabled) ({ openList(kind) }) else null,
                listOpen = open == kind, onListClosed = { open = null }) { close -> devices?.invoke(kind, close) }
        }
    val shortcuts = if (!wide) Modifier else Modifier.onPreviewKeyEvent { event ->
        if (event.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
        val run = when (callControlShortcut(event.key.nativeKeyCode, event.isCtrlPressed, event.isShiftPressed, event.isMetaPressed, event.isAltPressed)) {
            "microphone" -> onToggleMute.takeUnless { disabled }
            "camera" -> onToggleCamera.takeIf { !disabled && mode == FlareCallMode.Video }
            "hangUp" -> onHangup
            else -> null
        }
        run?.invoke()
        run != null
    }
    BoxWithConstraints(shortcuts, contentAlignment = Alignment.TopCenter) {
        val column = callControlColumn(maxWidth)
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingLg)) {
            if (above.isNotEmpty()) {
                // Each key one gap wider than its disc, so discs stand a gap apart; a narrow screen shrinks the slack.
                Row(horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.Top) {
                    above.forEach { key ->
                        Box(Modifier.weight(1f, fill = false).width(size + gap), contentAlignment = Alignment.TopCenter) {
                            when (key.id) {
                                // The active disc marks the state that departs from a normal call: muted, camera off, speaker on.
                                "camera" -> CallKey(key, highlighted = !cameraOn, onToggleCamera, disabled)
                                "flipCamera" -> CallKey(key, highlighted = false, onSwitchCamera, disabled)
                                "startVideo" -> CallKey(key, highlighted = false, onStartVideo, disabled)
                                "addMember" -> CallKey(key, highlighted = false, onAddMember, disabled)
                            }
                        }
                    }
                }
            }
            Row(verticalAlignment = Alignment.Top) {
                bottom.forEach { key ->
                    Box(Modifier.width(column), contentAlignment = Alignment.TopCenter) {
                        when (key.id) {
                            "microphone" -> deviceKey(key, FlareCallDeviceKind.Microphone, muted, onToggleMute, microphoneName)
                            "hangUp" -> HangUpKey(key, onHangup)
                            "speaker" -> deviceKey(key, FlareCallDeviceKind.Speaker, !speakerPicker && speakerOn,
                                // A picker with no list to open has nothing to do (as Flutter and SwiftUI).
                                if (!speakerPicker) onToggleSpeaker
                                else if (devices != null) ({ openList(FlareCallDeviceKind.Speaker) }) else null, speakerName)
                        }
                    }
                }
            }
        }
    }
}

/**
 * One call key with its caption ([caption] if given, else its name) on one line. With [onList] the whole key, disc
 * and caption, opens its device list on a long press or a right click, and TalkBack offers it as the key's long
 * press; while [listOpen] the list ([list]) stands above the key, and [onListClosed] runs once it is dismissed.
 */
@Composable
private fun CallKey(
    key: FlareIconControlSpec,
    highlighted: Boolean,
    onClick: (() -> Unit)?,
    disabled: Boolean = false,
    caption: String? = null,
    onList: (() -> Unit)? = null,
    listOpen: Boolean = false,
    onListClosed: () -> Unit = {},
    list: @Composable (close: () -> Unit) -> Unit = {},
) {
    val colors = flareColors()
    val focus = remember { FocusRequester() }
    val inputMode = LocalInputModeManager.current
    Column(
        Modifier.flareDimmed(if (disabled) FlareOpacity.disabled else 1f).onSecondaryPress(onList),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
    ) {
        // A held key keeps its name, role and state, so TalkBack reads "microphone, on, disabled" rather than nothing.
        CallRoundKey(
            label = key.label, icon = key.icon, size = FlareSizes.componentCallControlSize,
            fill = if (highlighted) colors.callControlActive else colors.callControl,
            pressed = if (highlighted) colors.callControlActive else colors.callControlHover,
            tint = if (highlighted) colors.callOnControlActive else colors.callOnStage,
            onClick = onClick ?: {}, enabled = !disabled && onClick != null, checked = key.checked,
            onLongClick = onList, modifier = Modifier.focusRequester(focus),
        )
        // The caption names the key's device or repeats its name, which the key already announces.
        Text(caption ?: key.label, color = colors.callOnStageSecondary, fontSize = FlareSizes.fontSizeSm, maxLines = 1,
            overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
            modifier = Modifier.clearAndSetSemantics {}.then(
                if (onList == null) Modifier else Modifier.pointerInput(onList) { detectTapGestures(onLongPress = { onList() }) }))
        if (listOpen) {
            val close = {
                onListClosed()
                // Back on the key it opened from, as a keyboard left it (3.6); a touch leaves no focus behind.
                if (inputMode.inputMode == InputMode.Keyboard) focus.requestFocus()
            }
            CallDeviceListPanel(onDismiss = close) { list(close) }
        }
    }
}

/** A right click (a mouse's secondary button) runs [action] before the key underneath takes the press. */
private fun Modifier.onSecondaryPress(action: (() -> Unit)?): Modifier = if (action == null) this else pointerInput(action) {
    awaitPointerEventScope {
        while (true) {
            val event = awaitPointerEvent(PointerEventPass.Initial)
            if (event.type == PointerEventType.Press && event.buttons.isSecondaryPressed) {
                event.changes.forEach { it.consume() }
                action()
            }
        }
    }
}

/** 3.6's panel: 280 wide on `colors.call.popover`, `radius.card`, padding `spacing.md`, `spacing.sm` above its key. */
@Composable
private fun CallDeviceListPanel(onDismiss: () -> Unit, content: @Composable () -> Unit) {
    val density = LocalDensity.current
    val position = remember(density) {
        with(density) { CallDeviceListPosition(gap = FlareSizes.spacingSm.roundToPx(), margin = FlareSizes.spacingMd.roundToPx()) }
    }
    val fromKeyboard = LocalInputModeManager.current.inputMode == InputMode.Keyboard
    AnchoredMenuPopup(position = position, onDismiss = onDismiss) {
        val focus = remember { FocusRequester() }
        var focusedInside by remember { mutableStateOf(false) }
        val keyboard = fromKeyboard || LocalInputModeManager.current.inputMode == InputMode.Keyboard
        val title = flareStrings().selectDevice
        Box(
            Modifier.width(FlareSizes.componentCallDevicePanelWidth).clip(RoundedCornerShape(FlareSizes.radiusCard))
                .background(flareColors().callPopover)
                .semantics { paneTitle = title }
                .onPreviewKeyEvent { event ->
                    if (event.key != Key.Escape) return@onPreviewKeyEvent false
                    if (event.type == KeyEventType.KeyDown) onDismiss()
                    true
                }
                .onFocusChanged { focusedInside = it.hasFocus }.focusRequester(focus).focusable()
                .verticalScroll(rememberScrollState()).padding(FlareSizes.spacingMd),
        ) { CompositionLocalProvider(LocalCallDeviceKeyboard provides keyboard, content = content) }
        LaunchedEffect(keyboard) {
            // Let a selectable row claim focus first. Empty or busy lists still handle Escape.
            withFrameNanos {}
            if (!focusedInside) focus.requestFocus()
        }
    }
}

/** Hang up with 挂断 under it (§12.17), the size of the keys beside it; without [onClick] (the call ended) it is held. */
@Composable
private fun HangUpKey(key: FlareIconControlSpec, onClick: (() -> Unit)?) {
    val colors = flareColors()
    Column(
        Modifier.flareDimmed(if (onClick == null) FlareOpacity.disabled else 1f),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
    ) {
        CallRoundKey(label = key.label, icon = key.icon, size = FlareSizes.componentCallControlSize, fill = colors.callHangup,
            pressed = colors.callHangupPressed, onClick = onClick ?: {}, enabled = onClick != null)
        Text(key.label, color = colors.callOnStageSecondary, fontSize = FlareSizes.fontSizeSm, maxLines = 1,
            overflow = TextOverflow.Ellipsis, modifier = Modifier.clearAndSetSemantics {})
    }
}

/** The small round keys of the call chrome (minimize, expand, the dock's keys): `component.callDockKeySize`. */
internal val callSmallKeySize: Dp get() = FlareSizes.componentCallDockKeySize

/**
 * A round call key (3.0, 3.2, §12.10): a disc of [size] in [fill] that turns [pressed] while pressed or hovered and
 * scales to 0.98 while pressed (`transitions.fast`; colour only under reduced motion), with a 2-wide `borderSelected` ring 3
 * outside the circle while it has keyboard focus. [label], [checked] and [enabled] are what TalkBack reads.
 */
@Composable
internal fun CallRoundKey(
    label: String,
    icon: String,
    size: Dp,
    fill: Color,
    pressed: Color,
    onClick: (() -> Unit)?,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    checked: Boolean? = null,
    tint: Color = flareColors().callOnStage,
    iconSize: Dp = FlareSizes.iconSizeLg,
    onLongClick: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val source = remember { MutableInteractionSource() }
    val down by source.collectIsPressedAsState()
    val hovered by source.collectIsHoveredAsState()
    val focused by source.collectIsFocusedAsState()
    val reducedMotion = flareReducedMotion()
    val disc by animateColorAsState(if (enabled && (down || hovered)) pressed else fill,
        tween(FlareMotion.fast, easing = FlareMotion.fastEasing), label = "call-key-fill")
    val scale by animateFloatAsState(if (enabled && down && !reducedMotion) FlareSizes.componentPressScale else 1f,
        tween(FlareMotion.fast, easing = FlareMotion.fastEasing), label = "call-key-scale")
    // 3.2: the ring is `component.focusRingWidth` wide and stands `component.focusRingOffset` off the disc.
    val ringInset = size / 2 + FlareSizes.componentFocusRingOffset
    FlareIconControl(
        label = label, onClick = onClick, enabled = enabled, checked = checked, minSize = maxOf(size, FlareSizes.touchTarget),
        interactionSource = source, onLongClick = onLongClick, onLongClickLabel = flareStrings().selectDevice,
        // Drawn ahead of the control's clip, so the ring follows the disc outside it.
        modifier = modifier.drawBehind {
            if (focused) {
                val width = FlareSizes.componentFocusRingWidth.toPx()
                drawCircle(colors.borderSelected, radius = ringInset.toPx() + width / 2, style = Stroke(width))
            }
        },
    ) {
        Box(Modifier.size(size).graphicsLayer { scaleX = scale; scaleY = scale }.clip(CircleShape).background(disc))
        Icon(flareIconVector(icon), contentDescription = null, tint = tint, modifier = Modifier.size(iconSize))
    }
}

/** The collapse key that shrinks a call into its dock (3.1), read 最小化. */
@Composable
internal fun CallMinimizeKey(onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = flareColors()
    CallRoundKey(label = flareStrings().callMinimize, icon = "collapse", size = callSmallKeySize, fill = colors.callControl,
        pressed = colors.callControlHover, onClick = onClick, modifier = modifier, iconSize = FlareSizes.iconSizeMd)
}

/** Reconnecting's `color.warning` dot (3.3, 3.5): it pulses, and holds still under reduced motion. */
@Composable
internal fun CallReconnectDot() {
    val colors = flareColors()
    val pulse = if (flareReducedMotion()) 1f else rememberInfiniteTransition(label = "call-reconnect")
        .animateFloat(1f, 0.35f, infiniteRepeatable(tween(800), RepeatMode.Reverse), label = "pulse").value
    Box(Modifier.size(FlareSizes.spacingSm).graphicsLayer { alpha = pulse }.clip(CircleShape).background(colors.warning))
}
