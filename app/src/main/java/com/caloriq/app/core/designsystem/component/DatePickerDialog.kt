package com.caloriq.app.core.designsystem.component

import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.TextButton
import androidx.compose.material3.Text
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.caloriq.app.R
import java.time.LocalDate

private const val MILLIS_PER_DAY = 86_400_000L

/** Material date picker working in [LocalDate] (the picker itself uses UTC midnight millis). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CaloriqDatePickerDialog(
    initialDate: LocalDate,
    onDateSelected: (LocalDate) -> Unit,
    onDismiss: () -> Unit,
) {
    val state = rememberDatePickerState(initialSelectedDateMillis = initialDate.toEpochDay() * MILLIS_PER_DAY)
    DatePickerDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            TextButton(
                onClick = {
                    state.selectedDateMillis?.let { onDateSelected(LocalDate.ofEpochDay(it / MILLIS_PER_DAY)) }
                    onDismiss()
                },
            ) { Text(stringResource(R.string.entry_ok)) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.entry_cancel)) }
        },
    ) {
        DatePicker(state = state)
    }
}
