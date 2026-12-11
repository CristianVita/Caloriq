package com.caloriq.app.feature.foodentry

import android.text.format.DateFormat
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.outlined.CalendarToday
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimeInput
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqDatePickerDialog
import com.caloriq.app.core.designsystem.component.SectionHeader
import com.caloriq.app.core.designsystem.theme.CaloriqTheme
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.ui.NutritionFormat
import com.caloriq.app.core.ui.formatDate
import com.caloriq.app.core.ui.formatGrams
import com.caloriq.app.core.ui.formatKcal
import com.caloriq.app.navigation.FoodEntryRoute
import java.time.LocalTime

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FoodEntryScreen(
    route: FoodEntryRoute,
    onDone: () -> Unit,
    viewModel: FoodEntryViewModel = viewModel(factory = FoodEntryViewModel.factory(route)),
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var showDeleteDialog by rememberSaveable { mutableStateOf(false) }
    var showDatePicker by rememberSaveable { mutableStateOf(false) }
    var showTimePicker by rememberSaveable { mutableStateOf(false) }

    LaunchedEffect(state.isFinished) { if (state.isFinished) onDone() }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        topBar = {
            TopAppBar(
                title = {
                    Text(stringResource(if (state.isEditing) R.string.entry_title_edit else R.string.entry_title_new))
                },
                navigationIcon = {
                    IconButton(onClick = onDone) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.entry_back))
                    }
                },
                actions = {
                    if (state.isEditing) {
                        IconButton(onClick = { showDeleteDialog = true }) {
                            Icon(Icons.Outlined.Delete, stringResource(R.string.entry_delete))
                        }
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background),
            )
        },
    ) { innerPadding ->
        if (state.isLoading) return@Scaffold
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .imePadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Spacing.screenHorizontal, vertical = Spacing.md),
            verticalArrangement = Arrangement.spacedBy(Spacing.sm),
        ) {
            FoodEntryFields(state, viewModel)
            CalculatedCard(state.form)
            MealDateTimeFields(
                state = state,
                onSelectMeal = viewModel::selectMeal,
                onPickDate = { showDatePicker = true },
                onPickTime = { showTimePicker = true },
            )
            Button(
                onClick = viewModel::save,
                enabled = !state.isSaving,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = Spacing.md),
            ) { Text(stringResource(R.string.entry_save)) }
        }
    }

    if (showDeleteDialog) {
        AlertDialog(
            onDismissRequest = { showDeleteDialog = false },
            title = { Text(stringResource(R.string.entry_delete_title)) },
            text = { Text(stringResource(R.string.entry_delete_body)) },
            confirmButton = {
                TextButton(onClick = { showDeleteDialog = false; viewModel.delete() }) {
                    Text(stringResource(R.string.entry_delete), color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteDialog = false }) { Text(stringResource(R.string.entry_cancel)) }
            },
        )
    }
    if (showDatePicker) {
        CaloriqDatePickerDialog(
            initialDate = state.date,
            onDateSelected = viewModel::selectDate,
            onDismiss = { showDatePicker = false },
        )
    }
    if (showTimePicker) {
        TimePickerDialog(
            initialTime = state.time,
            onTimeSelected = viewModel::selectTime,
            onDismiss = { showTimePicker = false },
        )
    }
}

@Composable
private fun FoodEntryFields(state: FoodEntryUiState, viewModel: FoodEntryViewModel) {
    val form = state.form
    val errors = state.errors
    OutlinedTextField(
        value = form.name,
        onValueChange = { v -> viewModel.updateForm(FormField.NAME) { it.copy(name = v) } },
        label = { Text(stringResource(R.string.entry_food_name)) },
        singleLine = true,
        isError = FormField.NAME in errors,
        supportingText = errors[FormField.NAME]?.let { { Text(errorText(it)) } },
        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
        modifier = Modifier.fillMaxWidth(),
    )

    SectionHeader(stringResource(R.string.entry_section_per_100g))
    NumberField(stringResource(R.string.entry_energy), form.energyKcal, stringResource(R.string.unit_kcal), errors[FormField.ENERGY]) { v ->
        viewModel.updateForm(FormField.ENERGY) { it.copy(energyKcal = v) }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(Spacing.sm)) {
        NumberField(stringResource(R.string.entry_protein), form.protein, stringResource(R.string.unit_g), errors[FormField.PROTEIN], Modifier.weight(1f)) { v ->
            viewModel.updateForm(FormField.PROTEIN) { it.copy(protein = v) }
        }
        NumberField(stringResource(R.string.entry_carbs), form.carbs, stringResource(R.string.unit_g), errors[FormField.CARBS], Modifier.weight(1f)) { v ->
            viewModel.updateForm(FormField.CARBS) { it.copy(carbs = v) }
        }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(Spacing.sm)) {
        NumberField(stringResource(R.string.entry_fat), form.fat, stringResource(R.string.unit_g), errors[FormField.FAT], Modifier.weight(1f)) { v ->
            viewModel.updateForm(FormField.FAT) { it.copy(fat = v) }
        }
        NumberField(stringResource(R.string.entry_fiber_optional), form.fiber, stringResource(R.string.unit_g), errors[FormField.FIBER], Modifier.weight(1f)) { v ->
            viewModel.updateForm(FormField.FIBER) { it.copy(fiber = v) }
        }
    }
    errors[FormField.MACROS]?.let {
        Text(errorText(it), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
    }

    SectionHeader(stringResource(R.string.entry_section_portion))
    NumberField(stringResource(R.string.entry_quantity), form.grams, stringResource(R.string.unit_g), errors[FormField.GRAMS]) { v ->
        viewModel.updateForm(FormField.GRAMS) { it.copy(grams = v) }
    }
}

@Composable
private fun NumberField(
    label: String,
    value: String,
    suffix: String,
    error: FieldError?,
    modifier: Modifier = Modifier,
    onValueChange: (String) -> Unit,
) {
    OutlinedTextField(
        value = value,
        onValueChange = { text -> if (text.all { it.isDigit() || it == '.' || it == ',' }) onValueChange(text) },
        label = { Text(label) },
        suffix = { Text(suffix) },
        singleLine = true,
        isError = error != null,
        supportingText = error?.let { { Text(errorText(it)) } },
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
        modifier = modifier.fillMaxWidth(),
    )
}

@Composable
private fun CalculatedCard(form: FoodEntryForm) {
    val preview = form.preview()
    val colors = CaloriqTheme.colors
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.medium,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.primaryContainer),
    ) {
        Column(Modifier.padding(Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
            if (preview == null) {
                Text(
                    stringResource(R.string.entry_calculated_hint),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onPrimaryContainer,
                )
                return@Column
            }
            val grams = parseDecimal(form.grams) ?: 0.0
            Text(
                stringResource(R.string.entry_calculated_for, NutritionFormat.grams(grams)),
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onPrimaryContainer,
            )
            Text(
                formatKcal(preview.energyKcal),
                style = MaterialTheme.typography.headlineMedium,
                color = MaterialTheme.colorScheme.onPrimaryContainer,
            )
            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.md)) {
                MacroValue(stringResource(R.string.macro_protein), formatGrams(preview.protein), colors.protein)
                MacroValue(stringResource(R.string.macro_carbs), formatGrams(preview.carbs), colors.carbs)
                MacroValue(stringResource(R.string.macro_fat), formatGrams(preview.fat), colors.fat)
                MacroValue(stringResource(R.string.macro_fiber), formatGrams(preview.fiber), colors.fiber)
            }
        }
    }
}

@Composable
private fun MacroValue(label: String, value: String, color: androidx.compose.ui.graphics.Color) {
    Column {
        Text(label, style = MaterialTheme.typography.labelSmall, color = color)
        Text(value, style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.onPrimaryContainer)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun MealDateTimeFields(
    state: FoodEntryUiState,
    onSelectMeal: (Long) -> Unit,
    onPickDate: () -> Unit,
    onPickTime: () -> Unit,
) {
    SectionHeader(stringResource(R.string.entry_meal))
    FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
        state.meals.forEach { meal ->
            FilterChip(
                selected = meal.id == state.selectedMealId,
                onClick = { onSelectMeal(meal.id) },
                label = { Text(meal.name) },
            )
        }
    }
    if (state.mealMissing) {
        Text(
            stringResource(R.string.error_meal_required),
            color = MaterialTheme.colorScheme.error,
            style = MaterialTheme.typography.bodySmall,
        )
    }
    Row(horizontalArrangement = Arrangement.spacedBy(Spacing.sm), verticalAlignment = Alignment.CenterVertically) {
        OutlinedButton(onClick = onPickDate, modifier = Modifier.weight(1f)) {
            Icon(Icons.Outlined.CalendarToday, contentDescription = stringResource(R.string.entry_date))
            Text(formatDate(state.date), modifier = Modifier.padding(start = Spacing.xs))
        }
        OutlinedButton(onClick = onPickTime, modifier = Modifier.weight(1f)) {
            Icon(Icons.Outlined.Schedule, contentDescription = stringResource(R.string.entry_time))
            Text(NutritionFormat.time(state.time), modifier = Modifier.padding(start = Spacing.xs))
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TimePickerDialog(
    initialTime: LocalTime,
    onTimeSelected: (LocalTime) -> Unit,
    onDismiss: () -> Unit,
) {
    val state = rememberTimePickerState(
        initialHour = initialTime.hour,
        initialMinute = initialTime.minute,
        is24Hour = DateFormat.is24HourFormat(LocalContext.current),
    )
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.entry_time)) },
        text = { TimeInput(state = state, modifier = Modifier.padding(top = 8.dp)) },
        confirmButton = {
            TextButton(onClick = { onTimeSelected(LocalTime.of(state.hour, state.minute)); onDismiss() }) {
                Text(stringResource(R.string.entry_ok))
            }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.entry_cancel)) } },
    )
}

@Composable
private fun errorText(error: FieldError): String = stringResource(
    when (error) {
        FieldError.REQUIRED -> R.string.error_required
        FieldError.INVALID_NUMBER -> R.string.error_invalid_number
        FieldError.OUT_OF_RANGE -> R.string.error_out_of_range
        FieldError.MACROS_EXCEED_100 -> R.string.error_macros_exceed
    },
)
