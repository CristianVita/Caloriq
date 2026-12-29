package com.caloriq.app.feature.today

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.outlined.RestaurantMenu
import androidx.compose.material3.Button
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqScreen
import com.caloriq.app.core.designsystem.component.EmptyState
import com.caloriq.app.core.model.PendingMeal
import com.caloriq.app.core.ui.DaySummary
import java.time.LocalDate
import java.time.LocalTime

/** Daily overview: what was eaten today against the daily targets. */
@Composable
fun TodayScreen(
    onEditGoals: () -> Unit,
    onAddFood: (mealId: Long) -> Unit,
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
        floatingActionButton = {
            FloatingActionButton(
                onClick = {
                    val meal = PendingMeal(PendingMeal.categoryAt(LocalTime.now()), LocalDate.now())
                    onAddFood(meal.toMealId())
                },
                containerColor = MaterialTheme.colorScheme.primary,
            ) { Icon(Icons.Filled.Add, contentDescription = stringResource(R.string.diary_add_food)) }
        },
    ) {
        item { DaySummary(state.totals, state.goals) }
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

