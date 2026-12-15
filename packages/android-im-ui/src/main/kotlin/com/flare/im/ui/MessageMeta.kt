package com.flare.im.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke

enum class FlareMessageMetaDensity { Compact, Normal }

/** The ring is white inside an outgoing bubble and the read accent on a surface. */
internal data class MessageMetaPalette(
    val text: Color,
    val read: Color,
    val glyph: Color?,
    val ring: Color,
    val ringCheck: Color,
)

internal fun messageMetaPalette(colors: FlareColors, tone: FlareMessageMetaTone): MessageMetaPalette = when (tone) {
    FlareMessageMetaTone.OnOutgoing -> MessageMetaPalette(
        text = colors.messageOutgoingForeground, read = colors.messageOutgoingForeground,
        glyph = colors.messageOutgoingForeground, ring = colors.messageOutgoingForeground,
        ringCheck = colors.messageOutgoingBackground,
    )
    FlareMessageMetaTone.Default -> MessageMetaPalette(
        text = colors.messageMetaForeground, read = colors.messageStatusRead, glyph = null,
        ring = colors.messageStatusRead, ringCheck = colors.bgPrimary,
    )
}

/**
 * Time, edited and ephemeral labels, and the viewer's own delivery mark.
 * Supply [conversationKind] for a group without a summary. The fallback is a single check.
 * [onReadReceiptOpen] makes a valid group ring a button. [resendDisabledReason] disables [onResend].
 */
@Composable
fun MessageMeta(
    timestamp: String = "",
    edited: Boolean = false,
    status: FlareMessageDeliveryStatus? = null,
    lifecycle: FlareMessageLifecycle? = null,
    ephemeral: FlareMessageEphemeralState = FlareMessageEphemeralState.None,
    density: FlareMessageMetaDensity = FlareMessageMetaDensity.Compact,
    placement: FlareMessageMetaPlacement = FlareMessageMetaPlacement.BubbleFooter,
    outgoing: Boolean = status != null || lifecycle != null,
    readSummary: FlareMessageReadSummary? = null,
    onResend: (() -> Unit)? = null,
    onReadReceiptOpen: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
    conversationKind: FlareConversationKind = if (readSummary == null) FlareConversationKind.Single else FlareConversationKind.Group,
    resendDisabledReason: String? = null,
) {
    val receipt = (lifecycle?.visualStatus ?: status)?.let {
        flareMessageReceiptPresentation(conversationKind, outgoing, it, readSummary)
    }
    MessageMetaContent(
        timestamp, edited, status, lifecycle, ephemeral, density, placement, outgoing, receipt, onReadReceiptOpen,
        modifier, inRow = false, onResend = onResend, resendDisabledReason = resendDisabledReason,
    )
}

/**
 * A message row supplies the presentation it announced. The row itself draws the external failure badge.
 * A reaction footer reserves the hit area so the ring and reaction keys never share a target.
 */
@Composable
internal fun MessageMetaContent(
    timestamp: String,
    edited: Boolean,
    status: FlareMessageDeliveryStatus?,
    lifecycle: FlareMessageLifecycle?,
    ephemeral: FlareMessageEphemeralState,
    density: FlareMessageMetaDensity,
    placement: FlareMessageMetaPlacement,
    outgoing: Boolean,
    receipt: FlareMessageReceiptPresentation?,
    onReadReceiptOpen: (() -> Unit)?,
    modifier: Modifier,
    inRow: Boolean,
    reserveTouchTarget: Boolean = false,
    onResend: (() -> Unit)? = null,
    resendDisabledReason: String? = null,
) {
    if (placement == FlareMessageMetaPlacement.None) return
    val strings = flareStrings()
    val effective = lifecycle?.visualStatus ?: status ?: FlareMessageDeliveryStatus.Sent
    val palette = messageMetaPalette(flareColors(), flareMessageMetaTone(placement, outgoing, effective))
    val ephemeralLabel = when (lifecycle?.ephemeral ?: ephemeral) {
        FlareMessageEphemeralState.None -> ""
        FlareMessageEphemeralState.ReadOnce -> strings.messageReadOnce
        FlareMessageEphemeralState.BurnAfterRead -> strings.messageBurnAfterRead
        FlareMessageEphemeralState.Expired -> strings.messageExpired
    }
    val labels = buildList {
        if (timestamp.isNotEmpty()) add(timestamp)
        if (edited || lifecycle?.mutation == FlareMessageMutationState.Edited) add(strings.messageEdited)
        if (ephemeralLabel.isNotEmpty()) add(ephemeralLabel)
    }
    Row(
        modifier = modifier.heightIn(min = FlareSizes.iconSizeSm),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(
            if (density == FlareMessageMetaDensity.Compact) 5.dp else FlareSizes.spacing2xs,
        ),
    ) {
        if (labels.isNotEmpty()) {
            val caption = FlareTextRoles.Caption
            Text(
                labels.joinToString(" · "), color = palette.text, fontSize = caption.fontSize,
                fontWeight = caption.fontWeight, lineHeight = caption.fontSize * caption.lineHeight, maxLines = 1,
            )
        }
        val mark = if (inRow) receipt?.metaMark else receipt?.mark
        when {
            receipt == null || mark == null -> Unit
            mark == FlareMessageReceiptMark.Failed -> MessageFailureBadge(onResend, resendDisabledReason)
            receipt.ring != null -> MessageReadRing(receipt.ring, palette, onReadReceiptOpen, reserveTouchTarget, inRow)
            else -> MessageDeliveryIcon(
                receipt, FlareMessageStatusVariant.Tick,
                tint = if (receipt.mark == FlareMessageReceiptMark.DoubleCheck) palette.read else palette.glyph,
                inRow = inRow,
            )
        }
    }
}

private const val TwelveOClock = -90f
private const val FullCircle = 360f

@Composable
private fun MessageReadRing(
    ring: FlareMessageReadRing,
    palette: MessageMetaPalette,
    onOpen: (() -> Unit)?,
    reserveTouchTarget: Boolean,
    inRow: Boolean,
) {
    val strings = flareStrings()
    val target = when {
        onOpen == null -> Modifier
        reserveTouchTarget -> Modifier.size(FlareSizes.touchTarget)
        else -> Modifier.flareTouchTargetAround()
    }
    MessageStatusHint(
        label = ring.label(strings),
        buttonLabel = ring.buttonLabel(strings, flareLocale()),
        focusableImage = false,
        modifier = target,
        onActivate = onOpen,
        inRow = inRow,
    ) {
        val size = Modifier.size(FlareSizes.componentReadReceiptRingSize)
        if (ring.state == FlareMessageReadRing.State.All) {
            Box(size.background(palette.ring, CircleShape), contentAlignment = Alignment.Center) {
                FlareIcon("check", size = FlareSizes.iconSizeXs, tint = palette.ringCheck)
            }
        } else {
            Canvas(size) {
                val stroke = 1.dp.toPx()
                drawCircle(palette.ring, radius = (this.size.minDimension - stroke) / 2, style = Stroke(stroke))
                if (ring.state == FlareMessageReadRing.State.Partial) {
                    drawArc(palette.ring, startAngle = TwelveOClock, sweepAngle = ring.fraction * FullCircle, useCenter = true)
                }
            }
        }
    }
}
