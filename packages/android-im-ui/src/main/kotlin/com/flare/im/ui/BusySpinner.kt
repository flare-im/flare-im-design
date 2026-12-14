package com.flare.im.ui

import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.progressSemantics
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

private const val FullCircle = 360f
private const val RightAngle = 90f

/** A measured transfer keeps its fraction even with reduced motion. */
internal fun progressArc(value: Double?): Float? = flareProgressBarValue(value).value?.let { (it * FullCircle).toFloat() }

/** The caller can supply a status label or include the spinner in an already named control. */
@Composable
internal fun BusySpinner(
    size: Dp, tint: Color, label: String? = null, value: Double? = null, modifier: Modifier = Modifier,
    track: Color? = null,
) {
    val sweep = progressArc(value)
    val angle = if (sweep != null || flareReducedMotion()) null else rememberInfiniteTransition(label = "progress").animateFloat(
        initialValue = 0f, targetValue = FullCircle,
        animationSpec = infiniteRepeatable(tween(FlareMotion.refreshLoop, easing = FlareMotion.refreshLoopEasing)),
        label = "rotation",
    )
    val status = when {
        sweep != null -> Modifier.progressSemantics(sweep / FullCircle)
        label != null -> Modifier.progressSemantics()
        else -> Modifier
    }
    val name = if (label == null) Modifier else Modifier.semantics { contentDescription = label }
    Canvas(modifier.size(size).then(status).then(name).padding(1.dp)) {
        val stroke = Stroke(width = if (track == null) 1.dp.toPx() else 2.dp.toPx(), cap = StrokeCap.Round)
        if (track != null) drawCircle(track, style = stroke)
        drawArc(
            color = tint,
            startAngle = if (sweep != null) -RightAngle else angle?.value ?: 0f,
            sweepAngle = sweep ?: if (track != null) RightAngle else (FullCircle - RightAngle),
            useCenter = false,
            style = stroke,
        )
    }
}
