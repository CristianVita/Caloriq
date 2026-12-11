package com.caloriq.app.feature.diary

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.outlined.EventNote
import androidx.compose.material.icons.filled.Add
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqDatePickerDialog
import com.caloriq.app.core.designsystem.component.CaloriqScreen
import com.caloriq.app.core.designsystem.component.EmptyState
import com.caloriq.app.core.designsystem.theme.CaloriqTheme
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.FoodEntry
import com.caloriq.app.core.model.NutritionTotals
import com.caloriq.app.core.ui.NutritionFormat
import com.caloriq.app.core.ui.formatDayLabel
import com.caloriq.app.core.ui.formatGrams
import com.caloriq.app.core.ui.formatKcal
import com.caloriq.app.core.ui.formatTotal
import java.time.LocalDate

@Composable
fun DiaryScreen(
    onAddEntry: (LocalDate) -> Unit,
    onEditEntry: (Long) -> Unit,
    modifier: Modifier = Modifier,
    viewModel: DiaryViewModel = viewModel(factory = DiaryViewModel.Factory),
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var showDatePicker by rememberSaveable { mutableStateOf(false) }

    CaloriqScreen(
        title = stringResource(R.string.diary_title),
        modifier = modifier,
        floatingActionButton = {
            ExtendedFloatingActionButton(
                onClick = { onAddEntry(state.date) },
                icon = { Icon(Icons.Filled.Add, contentDescription = null) },
                text = { Text(stringResource(R.string.diary_add_food)) },
            )
        },
    ) {
        item {
            DateSelector(
                date = state.date,
                onPrevious = viewModel::previousDay,
                onNext = viewModel::nextDay,
                onPick = { showDatePicker = true },
            )
        }
        when {
            state.isLoading -> Unit
            state.sections.isEmpty() -> item {
                EmptyState(
                    icon = Icons.AutoMirrored.Outlined.EventNote,
                    title = stringResource(R.string.diary_empty_title),
                    body = stringResource(R.string.diary_empty_body),
                )
            }
            else -> {
                item { DayTotalsCard(state.totals) }
                items(state.sections, key = { it.meal.id }) { section ->
                    MealSectionCard(section, onEditEntry)
                }
            }
        }
    }

    if (showDatePicker) {
        CaloriqDatePickerDialog(
            initialDate = state.date,
            onDateSelected = viewModel::selectDate,
            onDismiss = { showDatePicker = false },
        )
    }
}

@Composable
private fun DateSelector(date: LocalDate, onPrevious: () -> Unit, onNext: () -> Unit, onPick: () -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        IconButton(onClick = onPrevious) {
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, stringResource(R.string.diary_previous_day))
        }
        TextButton(onClick = onPick, modifier = Modifier.weight(1f)) {
            Text(formatDayLabel(date), style = MaterialTheme.typography.titleMedium)
        }
        IconButton(onClick = onNext) {
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, stringResource(R.string.diary_next_day))
        }
    }
}

@Composable
private fun DayTotalsCard(totals: NutritionTotals) {
    val colors = CaloriqTheme.colors
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.large,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.primaryContainer),
    ) {
        Column(Modifier.padding(Spacing.lg), verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
            Text(
                stringResource(R.string.diary_day_total),
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onPrimaryContainer,
            )
            Text(
                formatTotal(totals.energyKcal) { formatKcal(it) },
                style = MaterialTheme.typography.headlineMedium,
                color = MaterialTheme.colorScheme.onPrimaryContainer,
            )
            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
                TotalValue(stringResource(R.string.macro_protein), formatTotal(totals.protein) { formatGrams(it) }, colors.protein)
                TotalValue(stringResource(R.string.macro_carbs), formatTotal(totals.carbs) { formatGrams(it) }, colors.carbs)
                TotalValue(stringResource(R.string.macro_fat), formatTotal(totals.fat) { formatGrams(it) }, colors.fat)
                TotalValue(stringResource(R.string.macro_fiber), formatTotal(totals.fiber) { formatGrams(it) }, colors.fiber)
            }
            val anyIncomplete = listOf(totals.energyKcal, totals.protein, totals.carbs, totals.fat, totals.fiber)
                .any { it.value != null && !it.isComplete }
            if (anyIncomplete) {
                Text(
                    stringResource(R.string.totals_incomplete),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onPrimaryContainer,
                )
            }
        }
    }
}

@Composable
private fun TotalValue(label: String, value: String, color: Color) {
    Column {
        Text(label, style = MaterialTheme.typography.labelSmall, color = color)
        Text(value, style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.onPrimaryContainer)
    }
}

@Composable
private fun MealSectionCard(section: MealSection, onEditEntry: (Long) -> Unit) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.medium,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
    ) {
        Row(
            Modifier.padding(start = Spacing.md, end = Spacing.md, top = Spacing.md, bottom = Spacing.xs),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(section.meal.name, style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
            Text(
                formatTotal(section.totals.energyKcal) { formatKcal(it) },
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.primary,
            )
        }
        section.entries.forEachIndexed { index, entry ->
            if (index > 0) HorizontalDivider(Modifier.padding(horizontal = Spacing.md), color = MaterialTheme.colorScheme.outlineVariant)
            EntryRow(entry, onClick = { onEditEntry(entry.id) })
        }
    }
}

@Composable
private fun EntryRow(entry: FoodEntry, onClick: () -> Unit) {
    val nutrition = entry.nutrition
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = Spacing.md, vertical = Spacing.sm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(entry.foodName, style = MaterialTheme.typography.bodyLarge, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(
                stringResource(R.string.entry_subtitle, NutritionFormat.grams(entry.quantityGrams), NutritionFormat.time(entry.time)),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Text(formatKcal(nutrition.energyKcal), style = MaterialTheme.typography.bodyMedium)
    }
}
