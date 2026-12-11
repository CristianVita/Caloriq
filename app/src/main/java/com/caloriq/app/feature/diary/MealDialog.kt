package com.caloriq.app.feature.diary

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CalendarToday
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardCapitalization
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqDatePickerDialog
import com.caloriq.app.core.designsystem.component.CaloriqTimePickerDialog
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.ui.NutritionFormat
import com.caloriq.app.core.ui.categoryLabel
import com.caloriq.app.core.ui.formatDate
import java.time.LocalDate
import java.time.LocalTime

private const val MAX_NAME_LENGTH = 40

/** Creates or edits a meal: category, optional custom name, date and time. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MealDialog(
    isEditing: Boolean,
    initial: MealDraft,
    onConfirm: (MealDraft) -> Unit,
    onDismiss: () -> Unit,
) {
    var category by rememberSaveable { mutableStateOf(initial.category) }
    var name by rememberSaveable { mutableStateOf(initial.customName.orEmpty()) }
    var epochDay by rememberSaveable { mutableStateOf(initial.date.toEpochDay()) }
    var minuteOfDay by rememberSaveable { mutableStateOf(initial.time.hour * 60 + initial.time.minute) }
    var showDatePicker by rememberSaveable { mutableStateOf(false) }
    var showTimePicker by rememberSaveable { mutableStateOf(false) }
    val date = LocalDate.ofEpochDay(epochDay)
    val time = LocalTime.of(minuteOfDay / 60, minuteOfDay % 60)

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(if (isEditing) R.string.meal_dialog_edit else R.string.meal_dialog_new)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                Text(stringResource(R.string.meal_dialog_category), style = MaterialTheme.typography.labelMedium)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                    MealCategory.entries.forEach { option ->
                        FilterChip(
                            selected = option == category,
                            onClick = { category = option },
                            label = { Text(categoryLabel(option)) },
                        )
                    }
                }
                OutlinedTextField(
                    value = name,
                    onValueChange = { if (it.length <= MAX_NAME_LENGTH) name = it },
                    label = { Text(stringResource(R.string.meal_dialog_name)) },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(horizontalArrangement = Arrangement.spacedBy(Spacing.sm), modifier = Modifier.fillMaxWidth()) {
                    OutlinedButton(onClick = { showDatePicker = true }, modifier = Modifier.weight(1.2f), contentPadding = PaddingValues(horizontal = Spacing.sm)) {
                        Icon(Icons.Outlined.CalendarToday, contentDescription = stringResource(R.string.entry_date))
                        Text(formatDate(date), maxLines = 1, softWrap = false, modifier = Modifier.padding(start = Spacing.xs))
                    }
                    OutlinedButton(onClick = { showTimePicker = true }, modifier = Modifier.weight(1f), contentPadding = PaddingValues(horizontal = Spacing.sm)) {
                        Icon(Icons.Outlined.Schedule, contentDescription = stringResource(R.string.entry_time))
                        Text(NutritionFormat.time(time), maxLines = 1, softWrap = false, modifier = Modifier.padding(start = Spacing.xs))
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = { onConfirm(MealDraft(category, name.trim().ifEmpty { null }, date, time)) }) {
                Text(stringResource(R.string.entry_save))
            }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.entry_cancel)) } },
    )

    if (showDatePicker) {
        CaloriqDatePickerDialog(
            initialDate = date,
            onDateSelected = { epochDay = it.toEpochDay() },
            onDismiss = { showDatePicker = false },
        )
    }
    if (showTimePicker) {
        CaloriqTimePickerDialog(
            initialTime = time,
            onTimeSelected = { minuteOfDay = it.hour * 60 + it.minute },
            onDismiss = { showTimePicker = false },
        )
    }
}
