package com.caloriq.app.feature.diary

import android.widget.Toast
import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.background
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
import androidx.compose.material3.FloatingActionButton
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
import androidx.compose.ui.draw.shadow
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
import com.caloriq.app.core.designsystem.component.EmptyState
import com.caloriq.app.core.designsystem.theme.CaloriqTheme
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.FoodEntry
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.NutrientTotal
import com.caloriq.app.core.model.PendingMeal
import com.caloriq.app.core.ui.DaySummary
import com.caloriq.app.core.ui.NutritionFormat
import com.caloriq.app.core.ui.SegmentBar
import com.caloriq.app.core.ui.animatedFromZero
import com.caloriq.app.core.ui.formatAmount
import com.caloriq.app.core.ui.formatDayLabel
import com.caloriq.app.core.ui.formatGrams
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
    var transferEntryId by rememberSaveable { mutableStateOf<Long?>(null) }
    var transferIsMove by rememberSaveable { mutableStateOf(false) }
    val context = LocalContext.current

    CaloriqScreen(
        title = stringResource(R.string.diary_title),
        modifier = modifier,
        floatingActionButton = {
            FloatingActionButton(
                onClick = { onAddFood(PendingMeal(PendingMeal.categoryAt(LocalTime.now()), state.date).toMealId()) },
                containerColor = MaterialTheme.colorScheme.primary,
            ) { Icon(Icons.Filled.Add, contentDescription = stringResource(R.string.diary_add_food)) }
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
                item { DaySummary(state.totals, state.goals) }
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
        item {
            TextButton(onClick = { showNewMeal = true }) { Text(stringResource(R.string.diary_add_meal)) }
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

@Composable
private fun MealSectionCard(
    section: MealSection,
    onAddFood: () -> Unit,
    onEditEntry: (Long) -> Unit,
    onTransferEntry: (entryId: Long, isMove: Boolean) -> Unit,
    onEditMeal: () -> Unit,
    onDeleteMeal: () -> Unit,
) {
    val colors = CaloriqTheme.colors
    val accent = colors.meal(section.meal.category)
    var expanded by rememberSaveable { mutableStateOf(true) }
    Card(
        // Shadow tinted with the meal colour. The size animation sits inside the card, because it clips.
        modifier = Modifier
            .fillMaxWidth()
            .shadow(8.dp, MaterialTheme.shapes.medium, ambientColor = accent, spotColor = accent),
        shape = MaterialTheme.shapes.medium,
        colors = CardDefaults.cardColors(containerColor = colors.card),
    ) {
        Column(Modifier.animateContentSize()) {
            Row(
                Modifier
                    .fillMaxWidth()
                    .background(accent)
                    .clickable { expanded = !expanded }
                    .padding(start = Spacing.md, top = Spacing.xs, bottom = Spacing.xs),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f)) {
                    Text(
                        mealLabel(section.meal),
                        style = MaterialTheme.typography.titleMedium,
                        color = Color.White,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(NutritionFormat.time(section.meal.time), style = MaterialTheme.typography.bodySmall, color = Color.White)
                }
                Text(
                    formatTotal(section.totals.energyKcal) { formatKcal(it) },
                    style = MaterialTheme.typography.titleLarge,
                    color = Color.White,
                )
                MealMenu(tint = Color.White, onEdit = onEditMeal, onDelete = onDeleteMeal)
            }
            if (section.entries.isNotEmpty()) {
                Column(
                    Modifier.padding(horizontal = Spacing.md, vertical = Spacing.sm),
                    verticalArrangement = Arrangement.spacedBy(Spacing.xs),
                ) {
                    macroShares(section.totals)?.let { shares ->
                        val grown = animatedFromZero(1f)
                        SegmentBar(
                            listOf(
                                shares.protein / 100f * grown to colors.protein,
                                shares.carbs / 100f * grown to colors.carbs,
                                shares.fat / 100f * grown to colors.fat,
                            ),
                            track = MaterialTheme.colorScheme.outlineVariant,
                            height = 8.dp,
                        )
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
                        MealMacro(R.string.macro_protein, section.totals.protein, colors.protein)
                        MealMacro(R.string.macro_carbs, section.totals.carbs, colors.carbs)
                        MealMacro(R.string.macro_fat, section.totals.fat, colors.fat)
                    }
                }
            }
            if (expanded) {
                if (section.entries.isEmpty()) {
                    Text(
                        stringResource(R.string.diary_meal_empty),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = Spacing.md, vertical = Spacing.xs),
                    )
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
                TextButton(onClick = onAddFood, modifier = Modifier.padding(horizontal = Spacing.xs)) {
                    Icon(Icons.Filled.Add, contentDescription = null)
                    Text(stringResource(R.string.diary_add_food), modifier = Modifier.padding(start = Spacing.xs))
                }
            }
        }
    }
}

@Composable
private fun MealMacro(label: Int, total: NutrientTotal, color: Color) {
    Column {
        Text(stringResource(label), style = MaterialTheme.typography.labelMedium, color = color)
        Text(formatTotal(total) { formatGrams(it) }, style = MaterialTheme.typography.titleSmall)
    }
}

@Composable
private fun MealMenu(tint: Color, onEdit: () -> Unit, onDelete: () -> Unit) {
    var expanded by rememberSaveable { mutableStateOf(false) }
    IconButton(onClick = { expanded = true }) {
        Icon(Icons.Filled.MoreVert, stringResource(R.string.diary_meal_menu), tint = tint)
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
