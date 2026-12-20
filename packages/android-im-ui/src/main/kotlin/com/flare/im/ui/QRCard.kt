package com.flare.im.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.floor
import kotlin.math.sqrt

/**
 * Personal QR name card. Spec: Profile/QRCard.
 *
 * The kit encodes [qrPayload] itself (byte mode UTF-8, error correction M, smallest version,
 * 4-module quiet zone) and draws crisp modules, dark on a light panel in both themes, so any
 * scanner reads it. While [phase] is `loading` or `refreshing` the frame spins; otherwise without a
 * payload — or with one too long for a QR code — it shows "QR code unavailable" instead; the card
 * never draws a look-alike matrix.
 */
@Composable
fun QRCard(
    name: String,
    subtitle: String? = null,
    avatarUrl: String? = null,
    qrPayload: String? = null,
    phase: String = "ready",
    refreshInMs: Long? = null,
    onRefresh: (() -> Unit)? = null,
    onSave: (() -> Unit)? = null,
    onShare: (() -> Unit)? = null,
    /** Scan instructions for the encoded destination, such as a group invitation. */
    hint: String? = null,
    avatarLocalPath: String? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val displayPayload = qrPayload?.takeIf { phase in listOf("ready", "offline") && (refreshInMs == null || refreshInMs > 0) }
    val symbol = remember(displayPayload) { displayPayload?.takeIf { it.isNotEmpty() }?.let(QrEncoder::encodeText) }
    val shape = RoundedCornerShape(16.dp)
    Column(
        Modifier.width(240.dp)
            .shadow(14.dp, shape, clip = false)
            .clip(shape).background(colors.bgPrimary)
            .border(1.dp, colors.borderPrimary, shape).padding(18.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Avatar(userId = name, displayName = name, size = 44.dp, avatarUrl = avatarUrl, localPath = avatarLocalPath)
            Spacer(Modifier.width(12.dp))
            Column {
                Text(name, color = colors.textPrimary, fontWeight = FontWeight.SemiBold,
                    fontSize = FlareSizes.fontSize2xl.value.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                subtitle?.takeIf { it.isNotEmpty() }?.let {
                    Text(it, modifier = Modifier.padding(top = FlareSizes.spacing3xs), color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm.value.sp,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
        FlareQrFrame(symbol = symbol, label = "${strings.qrCode}, $name", modifier = Modifier.padding(top = FlareSizes.spacingLg),
            loading = phase == "loading" || phase == "refreshing")
        if (symbol != null) {
            Text(hint ?: strings.qrCardHint, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm.value.sp,
                modifier = Modifier.fillMaxWidth().padding(top = FlareSizes.spacingMd),
                textAlign = TextAlign.Center)
        }
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            QrCardAction(
                label = if (symbol == null) strings.retry else strings.pluginPageRefresh,
                alignment = Alignment.CenterStart,
                action = onRefresh.takeUnless { phase == "loading" || phase == "refreshing" },
            )
            QrCardAction(strings.messageActionSave, Alignment.Center, onSave.takeIf { symbol != null })
            QrCardAction(strings.myInviteShare, Alignment.CenterEnd, onShare.takeIf { symbol != null })
        }
    }
}

@Composable
private fun RowScope.QrCardAction(label: String, alignment: Alignment, action: (() -> Unit)?) {
    Box(Modifier.weight(1f), contentAlignment = alignment) {
        if (action != null) {
            Button(
                label = label,
                variant = FlareButtonVariant.Quiet,
                size = FlareControlSize.Sm,
                appearance = FlareButtonAppearance.Text,
                onClick = action,
            )
        }
    }
}

@Composable
fun FlareQrMatrix(payload: String?, label: String, modifier: Modifier = Modifier) {
    val symbol = remember(payload) { payload?.takeIf { it.isNotEmpty() }?.let(QrEncoder::encodeText) }
    FlareQrFrame(symbol, label, modifier)
}

/** The scannable square and its light quiet zone, shared by contact and invite cards; a spinner while [loading] a code. */
@Composable
internal fun FlareQrFrame(symbol: QrSymbol?, label: String, modifier: Modifier = Modifier, loading: Boolean = false) {
    val colors = flareColors()
    val strings = flareStrings()
    val frameShape = RoundedCornerShape(FlareSizes.radiusLg)
    val frame = modifier.fillMaxWidth().aspectRatio(1f).clip(frameShape)
    if (symbol == null) {
        Box(
            frame.background(colors.bgSecondary).border(1.dp, colors.borderPrimary, frameShape).padding(FlareSizes.spacing2md),
            contentAlignment = Alignment.Center,
        ) {
            if (loading) {
                BusySpinner(FlareSizes.iconSizeLg, colors.primaryText, strings.loading)
            } else {
                Text(strings.qrCardUnavailable, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm.value.sp,
                    textAlign = TextAlign.Center)
            }
        }
    } else {
        // Scanners expect dark modules on a light ground, whatever the current theme is.
        val light = FlareColors.Light
        Box(frame.background(light.bgPrimary).border(1.dp, colors.borderPrimary, frameShape)) {
            QrCodeImage(
                symbol = symbol,
                color = light.textPrimary,
                modifier = Modifier.fillMaxSize().semantics {
                    contentDescription = label
                    role = Role.Image
                },
            )
        }
    }
}

/**
 * Paints [symbol] centred with its quiet zone, one rectangle per run of dark modules. Modules are
 * whole pixels and start on a whole pixel, so every edge is crisp.
 */
@Composable
private fun QrCodeImage(symbol: QrSymbol, color: Color, modifier: Modifier) {
    Canvas(modifier) {
        val count = symbol.size + 2 * QrEncoder.QUIET_ZONE
        // The whole quiet zone stays on the rounded light panel: a square corner clears a corner
        // arc of radius r once it sits r·(1 − 1/√2) inside.
        val inset = FlareSizes.radiusLg.toPx() * (1 - sqrt(0.5f))
        val side = size.minDimension - 2 * inset
        val whole = floor(side / count)
        val module = if (whole >= 1f) whole else side / count
        val left = floor((size.width - module * count) / 2) + module * QrEncoder.QUIET_ZONE
        val top = floor((size.height - module * count) / 2) + module * QrEncoder.QUIET_ZONE
        for (y in 0 until symbol.size) {
            var x = 0
            while (x < symbol.size) {
                if (!symbol.isDark(x, y)) {
                    x++
                    continue
                }
                val start = x
                while (x < symbol.size && symbol.isDark(x, y)) x++
                drawRect(
                    color = color,
                    topLeft = Offset(left + start * module, top + y * module),
                    size = Size((x - start) * module, module),
                )
            }
        }
    }
}


/** Exports the same real QR matrix as [FlareQrMatrix], with whole pixels and its four-module quiet zone. */
fun flareQrBitmap(payload: String, pixels: Int = 1024): android.graphics.Bitmap? {
    val symbol = payload.takeIf { it.isNotEmpty() }?.let(QrEncoder::encodeText) ?: return null
    val modules = symbol.size + 2 * QrEncoder.QUIET_ZONE
    val module = (pixels.coerceIn(128, 2048) / modules).coerceAtLeast(1)
    val side = modules * module
    val bitmap = android.graphics.Bitmap.createBitmap(side, side, android.graphics.Bitmap.Config.ARGB_8888)
    bitmap.eraseColor(android.graphics.Color.WHITE)
    val canvas = android.graphics.Canvas(bitmap)
    val paint = android.graphics.Paint().apply { color = android.graphics.Color.BLACK; isAntiAlias = false }
    for (y in 0 until symbol.size) for (x in 0 until symbol.size) if (symbol.isDark(x, y)) {
        val left = ((x + QrEncoder.QUIET_ZONE) * module).toFloat()
        val top = ((y + QrEncoder.QUIET_ZONE) * module).toFloat()
        canvas.drawRect(left, top, left + module, top + module, paint)
    }
    return bitmap
}
