package com.caloriq.app.feature.today

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.RestaurantMenu
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqScreen
import com.caloriq.app.core.designsystem.component.EmptyState
import com.caloriq.app.core.designsystem.theme.CaloriqTheme
import com.caloriq.app.core.designsystem.theme.Spacing

/**
 * Daily overview. For now it shows the layout skeleton (summary card + empty
 * state); real totals arrive with the food-logging feature.
 */
@Composable
fun TodayScreen(modifier: Modifier = Modifier) {
    CaloriqScreen(
        title = stringResource(R.string.today_title),
        modifier = modifier,
    ) {
        item { DailySummaryCard() }
        item {
            EmptyState(
                icon = Icons.Outlined.RestaurantMenu,
                title = stringResource(R.string.today_empty_title),
                body = stringResource(R.string.today_empty_body),
                badge = stringResource(R.string.coming_soon),
            )
        }
    }
}

@Composable
private fun DailySummaryCard(modifier: Modifier = Modifier) {
    val colors = CaloriqTheme.colors
    Box(
        modifier = modifier
            .fillMaxWidth()
            .clip(MaterialTheme.shapes.large)
            .background(Brush.linearGradient(listOf(colors.heroGradientStart, colors.heroGradientEnd)))
            .padding(Spacing.lg),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(Spacing.lg)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                CalorieRing(
                    progress = 0f,
                    trackColor = colors.onHero.copy(alpha = 0.2f),
                    progressColor = colors.onHero,
                    modifier = Modifier.size(96.dp),
                )
                Column(modifier = Modifier.padding(start = Spacing.lg)) {
                    Text(
                        text = "—",
                        style = MaterialTheme.typography.displaySmall,
                        color = colors.onHero,
                    )
                    Text(
                        text = stringResource(R.string.today_calories_remaining),
                        style = MaterialTheme.typography.bodyMedium,
                        color = colors.onHero.copy(alpha = 0.8f),
                    )
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
                MacroPill(stringResource(R.string.macro_protein), colors.protein, Modifier.weight(1f))
                MacroPill(stringResource(R.string.macro_carbs), colors.carbs, Modifier.weight(1f))
                MacroPill(stringResource(R.string.macro_fat), colors.fat, Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun MacroPill(label: String, dotColor: Color, modifier: Modifier = Modifier) {
    val onHero = CaloriqTheme.colors.onHero
    Column(
        modifier = modifier
            .clip(MaterialTheme.shapes.small)
            .background(onHero.copy(alpha = 0.12f))
            .padding(horizontal = Spacing.sm, vertical = Spacing.xs),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(8.dp).background(dotColor, CircleShape))
            Text(
                text = label,
                style = MaterialTheme.typography.labelMedium,
                color = onHero.copy(alpha = 0.85f),
                modifier = Modifier.padding(start = Spacing.xs),
            )
        }
        Text(text = "— g", style = MaterialTheme.typography.titleMedium, color = onHero)
    }
}

@Composable
private fun CalorieRing(
    progress: Float,
    trackColor: Color,
    progressColor: Color,
    modifier: Modifier = Modifier,
) {
    Canvas(modifier) {
        val stroke = Stroke(width = 10.dp.toPx(), cap = StrokeCap.Round)
        drawArc(trackColor, startAngle = 135f, sweepAngle = 270f, useCenter = false, style = stroke)
        if (progress > 0f) {
            drawArc(
                progressColor,
                startAngle = 135f,
                sweepAngle = 270f * progress.coerceIn(0f, 1f),
                useCenter = false,
                style = stroke,
            )
        }
    }
}

@Preview(name = "Light")
@Composable
private fun TodayScreenLightPreview() {
    CaloriqTheme(darkTheme = false) { TodayScreen() }
}

@Preview(name = "Dark")
@Composable
private fun TodayScreenDarkPreview() {
    CaloriqTheme(darkTheme = true) { TodayScreen() }
}
