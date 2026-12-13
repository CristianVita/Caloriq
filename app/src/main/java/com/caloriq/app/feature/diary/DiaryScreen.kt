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
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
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
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.NutritionTotals
import com.caloriq.app.core.ui.NutritionFormat
import com.caloriq.app.core.ui.formatDayLabel
import com.caloriq.app.core.ui.formatGrams
import com.caloriq.app.core.ui.formatAmount
import com.caloriq.app.core.ui.formatKcal
import com.caloriq.app.core.ui.formatTotal
import com.caloriq.app.core.ui.mealLabel
import java.time.LocalDate
import java.time.LocalTime
import java.time.temporal.ChronoUnit

@Composable
fun DiaryScreen(
    onAddFood: (mealId: Long) -> Unit,
    onEditEntry: (Long) -> Unit,
    modifier: Modifier = Modifier,
    viewModel: DiaryViewModel = viewModel(factory = DiaryViewModel.Factory),
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var showDatePicker by rememberSaveable { mutableStateOf(false) }
    var showNewMeal by rememberSaveable { mutableStateOf(false) }
    var editingMealId by rememberSaveable { mutableStateOf<Long?>(null) }
    var deletingMealId by rememberSaveable { mutableStateOf<Long?>(null) }

    CaloriqScreen(
        title = stringResource(R.string.diary_title),
        modifier = modifier,
        floatingActionButton = {
            ExtendedFloatingActionButton(
                onClick = { showNewMeal = true },
                icon = { Icon(Icons.Filled.Add, contentDescription = null) },
                text = { Text(stringResource(R.string.diary_add_meal)) },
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
                    MealSectionCard(
                        section = section,
                        onAddFood = { onAddFood(section.meal.id) },
                        onEditEntry = onEditEntry,
                        onEditMeal = { editingMealId = section.meal.id },
                        onDeleteMeal = { deletingMealId = section.meal.id },
                    )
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
    if (showNewMeal) {
        MealDialog(
            isEditing = false,
            initial = MealDraft(MealCategory.BREAKFAST, null, state.date, LocalTime.now().truncatedTo(ChronoUnit.MINUTES)),
            onConfirm = { viewModel.createMeal(it); showNewMeal = false },
            onDismiss = { showNewMeal = false },
        )
    }
    state.sections.firstOrNull { it.meal.id == editingMealId }?.meal?.let { meal ->
        MealDialog(
            isEditing = true,
            initial = MealDraft(meal.category, meal.customName, meal.date, meal.time),
            onConfirm = { viewModel.updateMeal(meal.id, it); editingMealId = null },
            onDismiss = { editingMealId = null },
        )
    }
    state.sections.firstOrNull { it.meal.id == deletingMealId }?.let { section ->
        AlertDialog(
            onDismissRequest = { deletingMealId = null },
            title = { Text(stringResource(R.string.diary_delete_meal_title)) },
            text = { Text(stringResource(R.string.diary_delete_meal_body)) },
            confirmButton = {
                TextButton(onClick = { viewModel.deleteMeal(section.meal.id); deletingMealId = null }) {
                    Text(stringResource(R.string.entry_delete), color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = { TextButton(onClick = { deletingMealId = null }) { Text(stringResource(R.string.entry_cancel)) } },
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
    val textColor = MaterialTheme.colorScheme.onPrimaryContainer
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.large,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.primaryContainer),
    ) {
        Column(Modifier.padding(Spacing.lg), verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
            Text(stringResource(R.string.diary_day_total), style = MaterialTheme.typography.labelMedium, color = textColor)
            Text(formatTotal(totals.energyKcal) { formatKcal(it) }, style = MaterialTheme.typography.headlineMedium, color = textColor)
            MacroTotalsRow(totals, textColor)
            IncompleteNote(totals, textColor)
        }
    }
}

@Composable
private fun MacroTotalsRow(totals: NutritionTotals, valueColor: Color) {
    val colors = CaloriqTheme.colors
    Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
        TotalValue(stringResource(R.string.macro_protein), formatTotal(totals.protein) { formatGrams(it) }, colors.protein, valueColor)
        TotalValue(stringResource(R.string.macro_carbs), formatTotal(totals.carbs) { formatGrams(it) }, colors.carbs, valueColor)
        TotalValue(stringResource(R.string.macro_fat), formatTotal(totals.fat) { formatGrams(it) }, colors.fat, valueColor)
        TotalValue(stringResource(R.string.macro_fiber), formatTotal(totals.fiber) { formatGrams(it) }, colors.fiber, valueColor)
    }
}

@Composable
private fun IncompleteNote(totals: NutritionTotals, color: Color) {
    val anyIncomplete = listOf(totals.energyKcal, totals.protein, totals.carbs, totals.fat, totals.fiber)
        .any { it.value != null && !it.isComplete }
    if (anyIncomplete) {
        Text(stringResource(R.string.totals_incomplete), style = MaterialTheme.typography.bodySmall, color = color)
    }
}

@Composable
private fun TotalValue(label: String, value: String, labelColor: Color, valueColor: Color) {
    Column {
        Text(label, style = MaterialTheme.typography.labelSmall, color = labelColor)
        Text(value, style = MaterialTheme.typography.titleSmall, color = valueColor)
    }
}

@Composable
private fun MealSectionCard(
    section: MealSection,
    onAddFood: () -> Unit,
    onEditEntry: (Long) -> Unit,
    onEditMeal: () -> Unit,
    onDeleteMeal: () -> Unit,
) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.medium,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
    ) {
        Row(
            Modifier.padding(start = Spacing.md, top = Spacing.xs),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(Modifier.weight(1f)) {
                Text(mealLabel(section.meal), style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(
                    NutritionFormat.time(section.meal.time),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            Text(
                formatTotal(section.totals.energyKcal) { formatKcal(it) },
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.primary,
            )
            MealMenu(onEdit = onEditMeal, onDelete = onDeleteMeal)
        }
        if (section.entries.isNotEmpty()) {
            Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                MacroTotalsRow(section.totals, MaterialTheme.colorScheme.onSurface)
                IncompleteNote(section.totals, MaterialTheme.colorScheme.onSurfaceVariant)
            }
            section.entries.forEach { entry ->
                HorizontalDivider(Modifier.padding(horizontal = Spacing.md), color = MaterialTheme.colorScheme.outlineVariant)
                EntryRow(entry, onClick = { onEditEntry(entry.id) })
            }
        } else {
            Text(
                stringResource(R.string.diary_meal_empty),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = Spacing.md, vertical = Spacing.xs),
            )
        }
        TextButton(onClick = onAddFood, modifier = Modifier.padding(horizontal = Spacing.xs)) {
            Icon(Icons.Filled.Add, contentDescription = null)
            Text(stringResource(R.string.diary_add_food), modifier = Modifier.padding(start = Spacing.xs))
        }
    }
}

@Composable
private fun MealMenu(onEdit: () -> Unit, onDelete: () -> Unit) {
    var expanded by rememberSaveable { mutableStateOf(false) }
    IconButton(onClick = { expanded = true }) {
        Icon(Icons.Filled.MoreVert, stringResource(R.string.diary_meal_menu))
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            DropdownMenuItem(
                text = { Text(stringResource(R.string.diary_edit_meal)) },
                onClick = { expanded = false; onEdit() },
            )
            DropdownMenuItem(
                text = { Text(stringResource(R.string.diary_delete_meal), color = MaterialTheme.colorScheme.error) },
                onClick = { expanded = false; onDelete() },
            )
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
                formatAmount(entry.quantity, entry.quantityUnit),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Text(formatKcal(nutrition.energyKcal), style = MaterialTheme.typography.bodyMedium)
    }
}
