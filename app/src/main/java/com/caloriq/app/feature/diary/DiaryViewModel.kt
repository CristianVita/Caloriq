package com.caloriq.app.feature.diary

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.preferences.UserPreferencesRepository
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.model.DailyGoals
import com.caloriq.app.core.model.FoodEntry
import com.caloriq.app.core.model.Meal
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.MealTarget
import com.caloriq.app.core.model.NutritionTotals
import com.caloriq.app.di.caloriqApplication
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.time.Clock
import java.time.LocalDate

data class MealSection(
    val meal: Meal,
    val entries: List<FoodEntry>,
    val totals: NutritionTotals,
)

data class DiaryUiState(
    val date: LocalDate,
    val isLoading: Boolean = true,
    val sections: List<MealSection> = emptyList(),
    val totals: NutritionTotals = NutritionTotals.of(emptyList()),
    val goals: DailyGoals? = null,
)

class DiaryViewModel(
    private val savedStateHandle: SavedStateHandle,
    private val repository: FoodLogRepository,
    preferences: UserPreferencesRepository,
    clock: Clock = Clock.systemDefaultZone(),
) : ViewModel() {

    private val today = LocalDate.now(clock)
    private val selectedEpochDay = savedStateHandle.getStateFlow(KEY_EPOCH_DAY, today.toEpochDay())

    @OptIn(ExperimentalCoroutinesApi::class)
    val uiState: StateFlow<DiaryUiState> = selectedEpochDay
        .flatMapLatest { epochDay ->
            val date = LocalDate.ofEpochDay(epochDay)
            combine(
                repository.observeMeals(date, date),
                repository.observeEntries(date, date),
                preferences.userPreferences,
            ) { meals, entries, prefs ->
                buildState(date, meals, entries).copy(goals = prefs.goals)
            }
        }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), DiaryUiState(date = today))

    fun previousDay() = shiftDays(-1)

    fun nextDay() = shiftDays(1)

    fun selectDate(date: LocalDate) {
        savedStateHandle[KEY_EPOCH_DAY] = date.toEpochDay()
    }

    fun createMeal(draft: MealDraft) {
        viewModelScope.launch { repository.createMeal(draft) }
    }

    fun updateMeal(id: Long, draft: MealDraft) {
        viewModelScope.launch { repository.updateMeal(id, draft) }
    }

    fun deleteMeal(id: Long) {
        viewModelScope.launch { repository.deleteMeal(id) }
    }

    fun mealsOn(date: LocalDate): Flow<List<Meal>> = repository.observeMeals(date, date)

    fun moveEntry(id: Long, target: MealTarget) {
        viewModelScope.launch { repository.moveEntry(id, target) }
    }

    fun copyEntry(id: Long, target: MealTarget) {
        viewModelScope.launch { repository.copyEntry(id, target) }
    }

    private fun shiftDays(days: Long) {
        savedStateHandle[KEY_EPOCH_DAY] = selectedEpochDay.value + days
    }

    companion object {
        private const val KEY_EPOCH_DAY = "epoch_day"

        val Factory: ViewModelProvider.Factory = viewModelFactory {
            initializer {
                val container = caloriqApplication().container
                DiaryViewModel(createSavedStateHandle(), container.foodLogRepository, container.userPreferencesRepository)
            }
        }
    }
}

/** One section per meal in chronological order (meals arrive sorted); meals without foods are kept. */
internal fun buildState(date: LocalDate, meals: List<Meal>, entries: List<FoodEntry>): DiaryUiState {
    val byMeal = entries.groupBy { it.mealId }
    val sections = meals.map { meal ->
        val mealEntries = byMeal[meal.id].orEmpty()
        MealSection(meal, mealEntries, NutritionTotals.of(mealEntries.map { it.nutrition }))
    }
    return DiaryUiState(
        date = date,
        isLoading = false,
        sections = sections,
        totals = NutritionTotals.of(entries.map { it.nutrition }),
    )
}
