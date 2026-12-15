package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.hoverable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Error
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.window.Popup
import kotlinx.coroutines.delay

/** The five statuses of the SDK's MessageReceiptView. Delivery alone shows a single check. */
enum class FlareMessageDeliveryStatus { Pending, Sending, Sent, Read, Failed }

enum class FlareMessageStatusVariant { Tick, Compact }

/** Static delivery mark. The timeline places [MessageFailureBadge] beside the message on failure. */
@Composable
fun MessageStatus(
    status: FlareMessageDeliveryStatus,
    lifecycle: FlareMessageLifecycle? = null,
    variant: FlareMessageStatusVariant = FlareMessageStatusVariant.Tick,
    tint: Color? = null,
    onResend: (() -> Unit)? = null,
    resendDisabledReason: String? = null,
) {
    val effective = lifecycle?.visualStatus ?: status
    if (effective == FlareMessageDeliveryStatus.Failed) {
        MessageFailureBadge(onResend, resendDisabledReason)
    } else {
        val receipt = flareMessageReceiptPresentation(FlareConversationKind.Single, true, effective, null)
        MessageDeliveryIcon(receipt, variant, tint, inRow = false)
    }
}

@Composable
internal fun MessageDeliveryIcon(
    receipt: FlareMessageReceiptPresentation,
    variant: FlareMessageStatusVariant,
    tint: Color?,
    inRow: Boolean,
) {
    val colors = flareColors()
    val (icon, color) = when (receipt.mark) {
        FlareMessageReceiptMark.Dots -> "more" to colors.messageStatusPending
        FlareMessageReceiptMark.Clock -> "clock" to colors.messageStatusPending
        FlareMessageReceiptMark.Check -> "check" to colors.messageStatusSent
        FlareMessageReceiptMark.DoubleCheck -> "read" to colors.messageStatusRead
        null, FlareMessageReceiptMark.Ring, FlareMessageReceiptMark.Failed -> return
    }
    MessageStatusHint(label = receipt.label(flareStrings()), inRow = inRow) {
        FlareIcon(
            name = icon,
            size = if (variant == FlareMessageStatusVariant.Compact) FlareSizes.iconSizeXs else FlareSizes.iconSizeSm,
            tint = tint ?: color,
        )
    }
}

internal fun messageStatusResendable(
    status: FlareMessageDeliveryStatus,
    hasOnResend: Boolean,
    disabledReason: String? = null,
): Boolean = status == FlareMessageDeliveryStatus.Failed && hasOnResend && disabledReason == null

@Composable
internal fun MessageFailureBadge(
    onResend: (() -> Unit)?,
    disabledReason: String?,
    modifier: Modifier = Modifier,
) {
    val strings = flareStrings()
    val retry = if (messageStatusResendable(FlareMessageDeliveryStatus.Failed, onResend != null, disabledReason)) onResend else null
    MessageStatusHint(
        label = disabledReason ?: if (retry == null) strings.messageFailed else strings.messageSendFailedRetry,
        modifier = modifier.size(FlareSizes.touchTarget),
        onActivate = retry,
        retryLabel = strings.retry,
        disabledHint = disabledReason != null,
    ) {
        Icon(Icons.Filled.Error, contentDescription = null, tint = flareColors().messageStatusFailed,
            modifier = Modifier.size(FlareSizes.iconSizeLg))
    }
}

internal fun showMessageHint(windowActive: Boolean, hovered: Boolean, focused: Boolean, tapped: Boolean) =
    windowActive && (hovered || focused || tapped)

/** A non-layout hint shared by the checks, ring and failure badge. The disabled badge explains itself on touch. */
@Composable
internal fun MessageStatusHint(
    label: String,
    modifier: Modifier = Modifier,
    buttonLabel: String = label,
    onActivate: (() -> Unit)? = null,
    retryLabel: String? = null,
    disabledHint: Boolean = false,
    inRow: Boolean = false,
    focusableImage: Boolean = true,
    content: @Composable () -> Unit,
) {
    val interaction = remember { MutableInteractionSource() }
    val hovered by interaction.collectIsHoveredAsState()
    var focused by remember { mutableStateOf(false) }
    var tapped by remember(disabledHint) { mutableStateOf(false) }
    val action = when {
        onActivate != null -> Modifier.receiptButton(buttonLabel, retryLabel, onActivate)
        disabledHint -> Modifier.pointerInput(Unit) { detectTapGestures { tapped = true } }
            .semantics { role = Role.Button; contentDescription = label; disabled() }
        // The merged row already includes this name. The image retains its own name in isolation.
        inRow -> Modifier.clearAndSetSemantics {}
        else -> Modifier
    }
    if (tapped) LaunchedEffect(Unit) {
        delay(flareToastDurationMs(ToastVariant.Warning, null, null))
        tapped = false
    }
    Box(
        modifier.hoverable(interaction).navigationFocusRing { focused = it }.then(action),
        contentAlignment = Alignment.Center,
    ) {
        if (onActivate == null && !disabledHint) {
            val focus = if (focusableImage) Modifier.focusable() else Modifier
            Box(focus.semantics { role = Role.Image; contentDescription = label }) { content() }
        } else {
            content()
        }
        if (showMessageHint(LocalWindowInfo.current.isWindowFocused, hovered, focused, tapped)) ReceiptPopup(label)
    }
}

@Composable
private fun ReceiptPopup(label: String) {
    val colors = flareColors()
    Popup(popupPositionProvider = remember { ActionMenuPositionProvider(shadowRoom = 0, edgeMargin = 0) }) {
        Box(
            Modifier.clearAndSetSemantics {}
                .background(colors.textPrimary, RoundedCornerShape(FlareSizes.radiusSm))
                .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacingXs),
        ) {
            Text(label, color = colors.bgPrimary, fontSize = FlareSizes.fontSizeSm)
        }
    }
}

/** The sheet opens in a dialog window. Leave focus on its trigger for the return on Escape. */
@Composable
private fun Modifier.receiptButton(label: String, retryLabel: String?, activate: () -> Unit): Modifier {
    val trigger = remember { FocusRequester() }
    val open = { trigger.requestFocus(); activate() }
    return focusRequester(trigger)
        .onKeyEvent { event ->
            // Clickable handles Enter.
            if (event.key != Key.Spacebar) return@onKeyEvent false
            if (event.type == KeyEventType.KeyUp) open()
            true
        }
        .clickable(role = Role.Button, onClickLabel = retryLabel, onClick = open)
        .semantics { contentDescription = label }
}
