package com.caloriq.app.feature.today

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.preferences.UserPreferencesRepository
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.model.DailyGoals
import com.caloriq.app.core.model.NutritionTotals
import com.caloriq.app.di.caloriqApplication
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import java.time.LocalDate

data class TodayUiState(
    val totals: NutritionTotals = NutritionTotals.of(emptyList()),
    val goals: DailyGoals? = null,
    val hasFood: Boolean = false,
)

@OptIn(ExperimentalCoroutinesApi::class)
class TodayViewModel(
    repository: FoodLogRepository,
    preferences: UserPreferencesRepository,
) : ViewModel() {

    private val date = MutableStateFlow(LocalDate.now())

    val uiState: StateFlow<TodayUiState> = combine(
        date.flatMapLatest { repository.observeEntries(it, it) },
        preferences.userPreferences,
    ) { entries, prefs ->
        TodayUiState(NutritionTotals.of(entries.map { it.nutrition }), prefs.goals, entries.isNotEmpty())
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), TodayUiState())

    /** The app may stay open past midnight. */
    fun refreshDate() {
        date.value = LocalDate.now()
    }

    companion object {
        val Factory: ViewModelProvider.Factory = viewModelFactory {
            initializer {
                val container = caloriqApplication().container
                TodayViewModel(container.foodLogRepository, container.userPreferencesRepository)
            }
        }
    }
}
