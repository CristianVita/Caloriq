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
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqScreen
import com.caloriq.app.core.designsystem.component.EmptyState
import com.caloriq.app.core.designsystem.theme.CaloriqTheme
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.NutrientTotal
import com.caloriq.app.core.ui.NutritionFormat
import com.caloriq.app.core.ui.formatGrams
import com.caloriq.app.core.ui.formatTotal
import kotlin.math.abs

/** Daily overview: what was eaten today against the daily targets. */
@Composable
fun TodayScreen(
    onEditGoals: () -> Unit,
    modifier: Modifier = Modifier,
    viewModel: TodayViewModel = viewModel(factory = TodayViewModel.Factory),
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    LifecycleResumeEffect(viewModel) {
        viewModel.refreshDate()
        onPauseOrDispose {}
    }
    CaloriqScreen(
        title = stringResource(R.string.today_title),
        modifier = modifier,
    ) {
        item { DailySummaryCard(state) }
        item {
            if (state.goals == null) {
                Button(onClick = onEditGoals, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.goals_set))
                }
            } else {
                OutlinedButton(onClick = onEditGoals, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.goals_edit))
                }
            }
        }
        if (!state.hasFood) {
            item {
                EmptyState(
                    icon = Icons.Outlined.RestaurantMenu,
                    title = stringResource(R.string.today_empty_title),
                    body = stringResource(R.string.today_empty_body),
                )
            }
        }
    }
}

@Composable
private fun DailySummaryCard(state: TodayUiState, modifier: Modifier = Modifier) {
    val colors = CaloriqTheme.colors
    val energy = state.totals.energyKcal
    val eaten = energy.value ?: 0.0
    val goal = state.goals?.energyKcal
    // Without targets the card shows what was eaten; with them, what is left.
    val number: String
    val caption: Int
    if (goal == null) {
        number = formatTotal(energy) { value ->
            value?.let(NutritionFormat::kcal) ?: stringResource(R.string.value_unknown)
        }
        caption = R.string.today_calories_eaten
    } else {
        val left = goal - eaten
        val text = if (energy.value == null) stringResource(R.string.value_unknown) else NutritionFormat.kcal(abs(left))
        // Unknown calories make "left" an upper limit and "over" a lower one.
        number = when {
            energy.value == null || energy.isComplete -> text
            left >= 0 -> stringResource(R.string.value_at_most, text)
            else -> stringResource(R.string.value_at_least, text)
        }
        caption = if (left >= 0) R.string.today_calories_remaining else R.string.today_calories_over
    }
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
                    progress = if (goal == null) 0f else (eaten / goal).toFloat(),
                    trackColor = colors.onHero.copy(alpha = 0.2f),
                    progressColor = colors.onHero,
                    modifier = Modifier.size(96.dp),
                )
                Column(modifier = Modifier.padding(start = Spacing.lg)) {
                    Text(text = number, style = MaterialTheme.typography.displaySmall, color = colors.onHero)
                    Text(
                        text = stringResource(caption),
                        style = MaterialTheme.typography.bodyMedium,
                        color = colors.onHero.copy(alpha = 0.8f),
                    )
                    if (goal != null) {
                        Text(
                            text = stringResource(R.string.today_eaten_of, NutritionFormat.kcal(eaten), goal.toString()),
                            style = MaterialTheme.typography.bodySmall,
                            color = colors.onHero.copy(alpha = 0.8f),
                        )
                    }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
                MacroPill(R.string.macro_protein, colors.protein, state.totals.protein, state.goals?.protein, Modifier.weight(1f))
                MacroPill(R.string.macro_carbs, colors.carbs, state.totals.carbs, state.goals?.carbs, Modifier.weight(1f))
                MacroPill(R.string.macro_fat, colors.fat, state.totals.fat, state.goals?.fat, Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun MacroPill(label: Int, dotColor: Color, total: NutrientTotal, goal: Int?, modifier: Modifier = Modifier) {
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
                text = stringResource(label),
                style = MaterialTheme.typography.labelMedium,
                color = onHero.copy(alpha = 0.85f),
                modifier = Modifier.padding(start = Spacing.xs),
            )
        }
        Text(
            text = formatTotal(total) { formatGrams(it) },
            style = MaterialTheme.typography.titleMedium,
            color = onHero,
        )
        if (goal != null) {
            Text(
                text = stringResource(R.string.today_macro_goal, goal),
                style = MaterialTheme.typography.labelSmall,
                color = onHero.copy(alpha = 0.8f),
            )
        }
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
