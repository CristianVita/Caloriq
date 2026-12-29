package com.caloriq.app.core.ui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.theme.CaloriqTheme
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.DailyGoals
import com.caloriq.app.core.model.NutrientTotal
import com.caloriq.app.core.model.NutritionTotals
import kotlin.math.abs

/** [value], reached smoothly: from zero when it first appears, from the previous value afterwards. */
@Composable
fun animatedFromZero(value: Float): Float {
    var target by remember { mutableStateOf(0f) }
    LaunchedEffect(value) { target = value }
    val animated by animateFloatAsState(target, tween(durationMillis = 700), label = "value")
    return animated
}

/** A rounded bar made of one or more coloured parts, each a fraction of the width. */
@Composable
fun SegmentBar(parts: List<Pair<Float, Color>>, track: Color, height: Dp, modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().height(height).clip(CircleShape).background(track)) {
        Row(Modifier.fillMaxWidth().fillMaxHeight()) {
            var used = 0f
            parts.forEach { (fraction, color) ->
                val share = fraction.coerceIn(0f, 1f - used)
                if (share > 0f) {
                    // Each part takes its fraction of the whole bar, not of what is left.
                    Box(Modifier.fillMaxWidth(share / (1f - used)).fillMaxHeight().background(color))
                    used += share
                }
            }
        }
    }
}

/** The day in one panel: calories left (or eaten, without targets) and the three macros. */
@Composable
fun DaySummary(totals: NutritionTotals, goals: DailyGoals?, modifier: Modifier = Modifier) {
    val colors = CaloriqTheme.colors
    val onHero = colors.onHero
    val energy = totals.energyKcal
    val eaten = energy.value ?: 0.0
    val goal = goals?.energyKcal
    val over = goal != null && eaten > goal

    val shown = animatedFromZero((if (goal == null) eaten else abs(goal - eaten)).toFloat())
    val text = if (energy.value == null && (goal != null || eaten == 0.0 && !energy.isComplete)) {
        stringResource(R.string.value_unknown)
    } else {
        NutritionFormat.kcal(shown.toDouble())
    }
    // Unknown calories make "left" an upper limit, "over" and "eaten" lower ones.
    val number = when {
        energy.value == null || energy.isComplete -> text
        goal != null && !over -> stringResource(R.string.value_at_most, text)
        else -> stringResource(R.string.value_at_least, text)
    }
    val caption = when {
        goal == null -> R.string.today_calories_eaten
        over -> R.string.today_calories_over
        else -> R.string.today_calories_remaining
    }

    Column(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                10.dp,
                MaterialTheme.shapes.large,
                ambientColor = if (over) colors.overGradientStart else colors.heroGradientStart,
                spotColor = if (over) colors.overGradientStart else colors.heroGradientStart,
            )
            .clip(MaterialTheme.shapes.large)
            .background(
                Brush.linearGradient(
                    if (over) listOf(colors.overGradientStart, colors.overGradientEnd)
                    else listOf(colors.heroGradientStart, colors.heroGradientEnd),
                ),
            )
            .padding(Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Spacing.md),
    ) {
        Column {
            Text(number, style = MaterialTheme.typography.displayLarge, color = onHero)
            Text(stringResource(caption), style = MaterialTheme.typography.titleMedium, color = onHero)
        }
        if (goal != null) {
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                SegmentBar(listOf(animatedFromZero((eaten / goal).toFloat()) to onHero), onHero.copy(alpha = 0.25f), 14.dp)
                Text(
                    stringResource(
                        R.string.summary_of_goal,
                        formatTotal(energy) { value -> value?.let(NutritionFormat::kcal) ?: stringResource(R.string.value_unknown) },
                        NutritionFormat.kcal(goal.toDouble()),
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                    color = onHero,
                )
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
            Macro(R.string.macro_protein, totals.protein, goals?.protein, colors.heroProtein, Modifier.weight(1f))
            Macro(R.string.macro_carbs, totals.carbs, goals?.carbs, colors.heroCarbs, Modifier.weight(1f))
            Macro(R.string.macro_fat, totals.fat, goals?.fat, colors.heroFat, Modifier.weight(1f))
        }
        if (totals.fiber.value != null) {
            Text(
                stringResource(R.string.diary_fiber, formatTotal(totals.fiber) { formatGrams(it) }),
                style = MaterialTheme.typography.bodySmall,
                color = onHero,
            )
        }
        val incomplete = listOf(energy, totals.protein, totals.carbs, totals.fat, totals.fiber)
            .any { it.value != null && !it.isComplete }
        if (incomplete) {
            Text(stringResource(R.string.totals_incomplete), style = MaterialTheme.typography.bodySmall, color = onHero)
        }
    }
}

@Composable
private fun Macro(label: Int, total: NutrientTotal, goal: Int?, color: Color, modifier: Modifier) {
    val onHero = CaloriqTheme.colors.onHero
    Column(modifier, verticalArrangement = Arrangement.spacedBy(Spacing.xxs)) {
        Text(stringResource(label), style = MaterialTheme.typography.labelLarge, color = color)
        if (goal != null && goal > 0) {
            val progress = animatedFromZero(((total.value ?: 0.0) / goal).toFloat())
            SegmentBar(listOf(progress to color), onHero.copy(alpha = 0.25f), 8.dp)
        }
        val value = formatTotal(total) { formatGrams(it) }
        Text(value, style = MaterialTheme.typography.titleMedium, color = onHero)
        if (goal != null) {
            Text(stringResource(R.string.today_macro_goal, goal), style = MaterialTheme.typography.labelSmall, color = onHero)
        }
    }
}
