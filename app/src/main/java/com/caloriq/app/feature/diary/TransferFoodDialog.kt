package com.caloriq.app.feature.diary

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqDatePickerDialog
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.Meal
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.MealTarget
import com.caloriq.app.core.ui.NutritionFormat
import com.caloriq.app.core.ui.categoryLabel
import com.caloriq.app.core.ui.formatDayLabel
import com.caloriq.app.core.ui.mealLabel
import kotlinx.coroutines.flow.Flow
import java.time.LocalDate

/**
 * Picks the day and meal a food is moved or copied to. Tapping a meal confirms. A category with no
 * meal on that day (snacks: always) can be created at the source meal's time.
 */
@Composable
internal fun TransferFoodDialog(
    isMove: Boolean,
    foodName: String,
    source: Meal,
    mealsOn: (LocalDate) -> Flow<List<Meal>>,
    onConfirm: (MealTarget) -> Unit,
    onDismiss: () -> Unit,
) {
    var epochDay by rememberSaveable { mutableLongStateOf(source.date.toEpochDay()) }
    var picking by rememberSaveable { mutableStateOf(false) }
    val date = LocalDate.ofEpochDay(epochDay)
    // Null until loaded, so a tap cannot create a duplicate of a meal that is still loading.
    val meals by key(date) { remember { mealsOn(date) }.collectAsStateWithLifecycle<List<Meal>?>(null) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(if (isMove) R.string.transfer_move_title else R.string.transfer_copy_title, foodName)) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                OutlinedButton(onClick = { picking = true }, modifier = Modifier.fillMaxWidth()) {
                    Text(formatDayLabel(date))
                }
                meals?.let { loaded ->
                    loaded.filterNot { isMove && it.id == source.id }.forEach { meal ->
                        Choice(mealLabel(meal) + " · " + NutritionFormat.time(meal.time)) {
                            onConfirm(MealTarget.Existing(meal.id))
                        }
                    }
                    MealCategory.entries
                        .filter { category -> category == MealCategory.SNACK || loaded.none { it.category == category } }
                        .forEach { category ->
                            Choice(stringResource(R.string.transfer_new_meal, categoryLabel(category))) {
                                onConfirm(MealTarget.New(MealDraft(category, null, date, source.time)))
                            }
                        }
                }
            }
        },
        confirmButton = {},
        dismissButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.entry_cancel)) } },
    )
    if (picking) {
        CaloriqDatePickerDialog(
            initialDate = date,
            onDateSelected = { epochDay = it.toEpochDay() },
            onDismiss = { picking = false },
        )
    }
}

@Composable
private fun Choice(label: String, onClick: () -> Unit) {
    Text(
        label,
        style = MaterialTheme.typography.bodyLarge,
        modifier = Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = Spacing.sm),
    )
}
