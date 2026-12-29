package com.caloriq.app.core.designsystem.component

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.dp

/** One coloured part of a donut, as a [fraction] of the whole circle. */
data class DonutSegment(val fraction: Float, val color: Color)

/** A ring filled clockwise from the top with [segments]; [content] sits in the middle. */
@Composable
fun DonutChart(
    segments: List<DonutSegment>,
    trackColor: Color,
    modifier: Modifier = Modifier,
    content: @Composable BoxScope.() -> Unit,
) {
    Box(modifier, contentAlignment = Alignment.Center) {
        Canvas(Modifier.matchParentSize()) {
            val width = 8.dp.toPx()
            val stroke = Stroke(width)
            val topLeft = androidx.compose.ui.geometry.Offset(width / 2, width / 2)
            val arcSize = androidx.compose.ui.geometry.Size(size.width - width, size.height - width)
            drawArc(trackColor, 0f, 360f, useCenter = false, topLeft = topLeft, size = arcSize, style = stroke)
            var start = -90f
            segments.forEach { segment ->
                val sweep = 360f * segment.fraction.coerceIn(0f, 1f)
                drawArc(segment.color, start, sweep, useCenter = false, topLeft = topLeft, size = arcSize, style = stroke)
                start += sweep
            }
        }
        content()
    }
}
