package com.caloriq.app.feature.diary

import android.widget.Toast
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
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
import androidx.compose.material3.LinearProgressIndicator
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqDatePickerDialog
import com.caloriq.app.core.designsystem.component.CaloriqScreen
import com.caloriq.app.core.designsystem.component.DonutChart
import com.caloriq.app.core.designsystem.component.DonutSegment
import com.caloriq.app.core.designsystem.component.EmptyState
import com.caloriq.app.core.designsystem.theme.CaloriqTheme
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.DailyGoals
import com.caloriq.app.core.model.FoodEntry
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.NutrientTotal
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
import kotlin.math.abs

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
    var transferEntryId by rememberSaveable { mutableStateOf<Long?>(null) }
    var transferIsMove by rememberSaveable { mutableStateOf(false) }
    val context = LocalContext.current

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
                item { DayTotalsCard(state.totals, state.goals) }
                items(state.sections, key = { it.meal.id }) { section ->
                    MealSectionCard(
                        section = section,
                        onAddFood = { onAddFood(section.meal.id) },
                        onEditEntry = onEditEntry,
                        onTransferEntry = { id, isMove -> transferEntryId = id; transferIsMove = isMove },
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
    state.sections.firstNotNullOfOrNull { section ->
        section.entries.firstOrNull { it.id == transferEntryId }?.let { section.meal to it }
    }?.let { (meal, entry) ->
        TransferFoodDialog(
            isMove = transferIsMove,
            foodName = entry.foodName,
            source = meal,
            mealsOn = viewModel::mealsOn,
            onConfirm = { target ->
                if (transferIsMove) viewModel.moveEntry(entry.id, target) else viewModel.copyEntry(entry.id, target)
                // The result may be on another day, out of sight.
                val message = if (transferIsMove) R.string.transfer_moved else R.string.transfer_copied
                Toast.makeText(context, message, Toast.LENGTH_SHORT).show()
                transferEntryId = null
            },
            onDismiss = { transferEntryId = null },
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

/** With targets the ring shows progress towards them; without, the macro split of the day. */
@Composable
private fun DayTotalsCard(totals: NutritionTotals, goals: DailyGoals?) {
    val textColor = MaterialTheme.colorScheme.onPrimaryContainer
    val colors = CaloriqTheme.colors
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.large,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.primaryContainer),
    ) {
        Column(Modifier.padding(Spacing.lg), verticalArrangement = Arrangement.spacedBy(Spacing.md)) {
            Text(stringResource(R.string.diary_day_total), style = MaterialTheme.typography.labelMedium, color = textColor)
            if (goals == null) {
                MacroDonut(totals, textColor, textColor.copy(alpha = 0.12f))
            } else {
                GoalRing(totals.energyKcal, goals.energyKcal, textColor)
                Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
                    MacroBar(R.string.macro_protein, totals.protein, goals.protein, colors.protein, textColor, Modifier.weight(1f))
                    MacroBar(R.string.macro_carbs, totals.carbs, goals.carbs, colors.carbs, textColor, Modifier.weight(1f))
                    MacroBar(R.string.macro_fat, totals.fat, goals.fat, colors.fat, textColor, Modifier.weight(1f))
                }
            }
            FiberLine(totals, textColor)
            IncompleteNote(totals, textColor)
        }
    }
}

@Composable
private fun GoalRing(energy: NutrientTotal, goal: Int, textColor: Color) {
    val eaten = energy.value ?: 0.0
    val left = goal - eaten
    val number = if (energy.value == null) stringResource(R.string.value_unknown) else NutritionFormat.kcal(abs(left))
    // Unknown calories make "left" an upper limit and "over" a lower one.
    val bounded = when {
        energy.value == null || energy.isComplete -> number
        left >= 0 -> stringResource(R.string.value_at_most, number)
        else -> stringResource(R.string.value_at_least, number)
    }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.lg)) {
        DonutChart(
            segments = listOf(
                DonutSegment(
                    (eaten / goal).toFloat(),
                    if (left >= 0) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.error,
                ),
            ),
            trackColor = textColor.copy(alpha = 0.12f),
            modifier = Modifier.size(132.dp),
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(bounded, style = MaterialTheme.typography.headlineSmall, color = textColor)
                Text(
                    stringResource(if (left >= 0) R.string.today_calories_remaining else R.string.today_calories_over),
                    style = MaterialTheme.typography.labelSmall,
                    color = textColor,
                )
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
            TotalValue(stringResource(R.string.diary_goal), formatKcal(goal.toDouble()), textColor, textColor)
            TotalValue(stringResource(R.string.diary_eaten), formatTotal(energy) { formatKcal(it) }, textColor, textColor)
        }
    }
}

@Composable
private fun MacroBar(label: Int, total: NutrientTotal, goal: Int?, color: Color, textColor: Color, modifier: Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(Spacing.xxs)) {
        Text(stringResource(label), style = MaterialTheme.typography.labelMedium, color = textColor)
        if (goal != null && goal > 0) {
            LinearProgressIndicator(
                progress = { ((total.value ?: 0.0) / goal).toFloat().coerceIn(0f, 1f) },
                modifier = Modifier.fillMaxWidth(),
                color = color,
                trackColor = textColor.copy(alpha = 0.12f),
                drawStopIndicator = {},
            )
        }
        Text(formatTotal(total) { formatGrams(it) }, style = MaterialTheme.typography.titleSmall, color = textColor)
        if (goal != null) {
            Text(stringResource(R.string.today_macro_goal, goal), style = MaterialTheme.typography.labelSmall, color = textColor)
        }
    }
}

/** Ring split by where the energy comes from, with kcal in the middle and each macro beside it. */
@Composable
private fun MacroDonut(totals: NutritionTotals, textColor: Color, trackColor: Color) {
    val colors = CaloriqTheme.colors
    val shares = macroShares(totals)
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
        DonutChart(
            segments = shares?.let {
                listOf(
                    DonutSegment(it.protein / 100f, colors.protein),
                    DonutSegment(it.carbs / 100f, colors.carbs),
                    DonutSegment(it.fat / 100f, colors.fat),
                )
            }.orEmpty(),
            trackColor = trackColor,
            modifier = Modifier.size(96.dp),
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(
                    formatTotal(totals.energyKcal) { it?.let(NutritionFormat::kcal) ?: stringResource(R.string.value_unknown) },
                    style = MaterialTheme.typography.titleMedium,
                    color = textColor,
                )
                Text(stringResource(R.string.diary_kcal), style = MaterialTheme.typography.labelSmall, color = textColor)
            }
        }
        MacroShare(R.string.macro_protein, shares?.protein, totals.protein, colors.protein, textColor, Modifier.weight(1f))
        MacroShare(R.string.macro_carbs, shares?.carbs, totals.carbs, colors.carbs, textColor, Modifier.weight(1f))
        MacroShare(R.string.macro_fat, shares?.fat, totals.fat, colors.fat, textColor, Modifier.weight(1f))
    }
}

@Composable
private fun MacroShare(label: Int, percent: Int?, total: NutrientTotal, color: Color, textColor: Color, modifier: Modifier) {
    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(
            percent?.let { stringResource(R.string.diary_percent, it) } ?: stringResource(R.string.value_unknown),
            style = MaterialTheme.typography.titleMedium,
            color = color,
        )
        Text(formatTotal(total) { formatGrams(it) }, style = MaterialTheme.typography.titleSmall, color = textColor)
        Text(stringResource(label), style = MaterialTheme.typography.labelSmall, color = textColor)
    }
}

@Composable
private fun FiberLine(totals: NutritionTotals, color: Color) {
    Text(
        stringResource(R.string.diary_fiber, formatTotal(totals.fiber) { formatGrams(it) }),
        style = MaterialTheme.typography.bodySmall,
        color = color,
    )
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
    onTransferEntry: (entryId: Long, isMove: Boolean) -> Unit,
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
            // With foods, the calories are in the middle of the ring below.
            if (section.entries.isEmpty()) {
                Text(
                    formatTotal(section.totals.energyKcal) { formatKcal(it) },
                    style = MaterialTheme.typography.titleSmall,
                    color = MaterialTheme.colorScheme.primary,
                )
            }
            MealMenu(onEdit = onEditMeal, onDelete = onDeleteMeal)
        }
        if (section.entries.isNotEmpty()) {
            Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                MacroDonut(section.totals, MaterialTheme.colorScheme.onSurface, MaterialTheme.colorScheme.outlineVariant)
                FiberLine(section.totals, MaterialTheme.colorScheme.onSurfaceVariant)
                IncompleteNote(section.totals, MaterialTheme.colorScheme.onSurfaceVariant)
            }
            section.entries.forEach { entry ->
                HorizontalDivider(Modifier.padding(horizontal = Spacing.md), color = MaterialTheme.colorScheme.outlineVariant)
                EntryRow(
                    entry,
                    onClick = { onEditEntry(entry.id) },
                    onMove = { onTransferEntry(entry.id, true) },
                    onCopy = { onTransferEntry(entry.id, false) },
                )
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
private fun EntryRow(entry: FoodEntry, onClick: () -> Unit, onMove: () -> Unit, onCopy: () -> Unit) {
    val nutrition = entry.nutrition
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(start = Spacing.md, top = Spacing.xs, bottom = Spacing.xs),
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
        EntryMenu(entry.foodName, onMove = onMove, onCopy = onCopy)
    }
}

@Composable
private fun EntryMenu(foodName: String, onMove: () -> Unit, onCopy: () -> Unit) {
    var expanded by rememberSaveable { mutableStateOf(false) }
    IconButton(onClick = { expanded = true }) {
        Icon(Icons.Filled.MoreVert, stringResource(R.string.diary_entry_menu, foodName))
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            Text(
                stringResource(R.string.diary_entry_menu_title),
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = Spacing.sm, vertical = Spacing.xs),
            )
            DropdownMenuItem(
                text = { Text(stringResource(R.string.diary_move_food)) },
                onClick = { expanded = false; onMove() },
            )
            DropdownMenuItem(
                text = { Text(stringResource(R.string.diary_copy_food)) },
                onClick = { expanded = false; onCopy() },
            )
        }
    }
}
