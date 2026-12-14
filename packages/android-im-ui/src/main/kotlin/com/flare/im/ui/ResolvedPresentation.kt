package com.flare.im.ui

import androidx.compose.foundation.layout.*
import androidx.compose.runtime.*
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier

private fun Any?.props(): Map<*, *> = this as? Map<*, *> ?: emptyMap<Any, Any>()
private fun Any?.words(): String = this as? String ?: ""
/** A review without a safe submit binding keeps its plain recovery document. */
internal fun hasResolvedPresentation(view: PluginViewModel): Boolean =
    view.available && (view.presentation?.get("renderer") == "redPacket.card" || redPacketReviewPlan(view) != null)

/** A copy and an offline view cannot start an action. Neither is an action in progress. */
internal data class ResolvedPacketAction(val busy: Boolean, val id: String?)

internal fun resolvedPacketAction(view: PluginViewModel, pending: Boolean, offline: Boolean): ResolvedPacketAction {
    val binding = view.presentation?.get("actions").props()["open"]
    val unknown = view.presentation?.get("props").props()["journal"].props()["known"] == false
    val action = view.actions.firstOrNull { it.id == binding && it.disabledReason == null }
    if (!view.available || PluginViewFormat.readOnly(view) || action == null || unknown) {
        return ResolvedPacketAction(busy = false, id = null)
    }
    return ResolvedPacketAction(busy = pending, id = action.id.takeUnless { offline })
}

/** Visual composition over resolved values. Requests are opaque IDs of visible actions. */
@Composable
internal fun ResolvedPresentation(
    view: PluginViewModel,
    busy: Boolean,
    offline: Boolean,
    onRequest: ((String) -> Unit)?,
    error: String? = null,
) {
    val props = view.presentation?.get("props").props()
    val review = redPacketReviewPlan(view)
    if (review != null) {
        val enabled = !busy && !offline && review.action.disabledReason == null &&
            props["journal"].props()["known"] != false && onRequest != null
        RedPacketReview(
            amount = FlareCurrencyFormat.amountText(review.amount, review.currency.orEmpty()) ?: review.amount,
            kindLabel = review.kindLabel,
            blessing = review.blessing,
            submitLabel = props["submitLabel"].words().ifEmpty { null },
            busy = busy,
            error = error ?: props["error"].words(),
            onSubmit = if (enabled) ({ onRequest?.invoke(review.action.id) }) else null,
        )
        return
    }
    val open = resolvedPacketAction(view, busy, offline)
    RedPacketCard(
        blessing = props["blessing"].words(),
        kind = redPacketKindOf(props["kind"]) ?: FlareRedPacketKind.Normal,
        state = flareRedPacketCardState(
            FlareRedPacketStatus.fromWire(props["status"] as? String) ?: FlareRedPacketStatus.Open,
            claimedByMe = props["claimedByMe"] == true,
            tapAction = if (props["canClaim"] == false) FlareRedPacketTapAction.Details else FlareRedPacketTapAction.Open,
        ),
        busy = open.busy,
        disabled = open.id == null,
        brandName = props["brandName"].words(),
        onOpen = if (open.id != null && onRequest != null) ({ onRequest(open.id) }) else null,
    )
}

/**
 * A scan code page (`flare.qr`): the presentation's props while the view is available, else null. The view itself
 * draws as the plain view (it keeps its fields, blocks and actions); the code goes above it.
 */
internal fun pluginQrPresentationProps(view: PluginViewModel): Map<*, *>? =
    view.presentation?.takeIf { view.available && it["renderer"] == "flare.qr" }?.let { it["props"].props() }

/** Remaining validity derives only from elapsed monotonic time since the resolved view was received. */
internal fun pluginQrRemainingMs(ttlMs: Long, receivedAtNanos: Long, nowNanos: Long): Long =
    (ttlMs - ((nowNanos - receivedAtNanos).coerceAtLeast(0L) / 1_000_000L)).coerceAtLeast(0L)

@Composable
internal fun PluginQrPresentation(props: Map<*, *>, receivedAtNanos: Long?, encodeQr: (suspend (String) -> String)?) {
    val token = (props["token"] as? String)?.takeIf { it.isNotBlank() } ?: return
    val receipt = receivedAtNanos ?: remember(props) { System.nanoTime() }
    val ttl = (props["ttlMs"] as? Number)?.toLong()?.coerceAtLeast(0L)
    var remaining by remember(receipt, ttl) { mutableStateOf(ttl?.let { pluginQrRemainingMs(it, receipt, System.nanoTime()) }) }
    val encoder by rememberUpdatedState(encodeQr)
    var payload by remember(token, receipt) { mutableStateOf<String?>(null) }
    var encoding by remember(token, receipt) { mutableStateOf(true) }
    LaunchedEffect(token, receipt) {
        payload = try { encoder?.invoke(token) } catch (cancelled: kotlinx.coroutines.CancellationException) { throw cancelled } catch (_: Exception) { null }
        encoding = false
    }
    LaunchedEffect(receipt, ttl) {
        if (ttl == null) return@LaunchedEffect
        do {
            remaining = pluginQrRemainingMs(ttl, receipt, System.nanoTime())
            if (remaining == 0L) break
            kotlinx.coroutines.delay(minOf(250L, remaining ?: 250L))
        } while (true)
    }
    val strings = flareStrings()
    Column(Modifier.fillMaxWidth(), horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
        when {
            remaining == 0L -> Text(strings.scanCodeExpired, color = flareColors().textSecondary)
            encoding -> BusySpinner(FlareSizes.iconSizeXl, flareColors().primaryText, flareStrings().loading)
            payload == null -> Text(strings.qrCardUnavailable, color = flareColors().textSecondary)
            else -> FlareQrMatrix(payload, strings.qrCode, Modifier.widthIn(max = androidx.compose.ui.unit.Dp(280f)))
        }
        (props["caption"] as? String)?.takeIf { it.isNotBlank() }?.let { Text(it, color = flareColors().textSecondary) }
    }
}
