package com.caloriq.app.feature.goals

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.preferences.UserPreferencesRepository
import com.caloriq.app.core.model.ActivityLevel
import com.caloriq.app.core.model.BodyProfile
import com.caloriq.app.core.model.DailyGoals
import com.caloriq.app.core.model.GoalCalculator
import com.caloriq.app.core.model.Sex
import com.caloriq.app.core.model.WeightGoal
import com.caloriq.app.di.caloriqApplication
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class GoalsUiState(
    val energy: String = "",
    val protein: String = "",
    val carbs: String = "",
    val fat: String = "",
    val sex: Sex = Sex.MALE,
    val age: String = "",
    val height: String = "",
    val weight: String = "",
    val activity: ActivityLevel = ActivityLevel.LIGHT,
    val goal: WeightGoal = WeightGoal.MAINTAIN,
    val hasSavedGoals: Boolean = false,
    val invalidGoals: Boolean = false,
    val invalidProfile: Boolean = false,
    val isFinished: Boolean = false,
)

class GoalsViewModel(private val preferences: UserPreferencesRepository) : ViewModel() {

    private val _uiState = MutableStateFlow(GoalsUiState())
    val uiState: StateFlow<GoalsUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            val goals = preferences.userPreferences.first().goals ?: return@launch
            _uiState.update {
                it.copy(
                    energy = goals.energyKcal.toString(),
                    protein = goals.protein?.toString().orEmpty(),
                    carbs = goals.carbs?.toString().orEmpty(),
                    fat = goals.fat?.toString().orEmpty(),
                    hasSavedGoals = true,
                )
            }
        }
    }

    fun change(transform: (GoalsUiState) -> GoalsUiState) {
        _uiState.update { transform(it).copy(invalidGoals = false, invalidProfile = false) }
    }

    /** Fills the target fields from the body data; nothing is saved yet. */
    fun calculate() {
        val state = _uiState.value
        val age = state.age.toIntOrNull()?.takeIf { it in 18..100 }
        val height = state.height.replace(',', '.').toDoubleOrNull()?.takeIf { it in 120.0..230.0 }
        val weight = state.weight.replace(',', '.').toDoubleOrNull()?.takeIf { it in 35.0..300.0 }
        if (age == null || height == null || weight == null) {
            _uiState.update { it.copy(invalidProfile = true) }
            return
        }
        val goals = GoalCalculator.calculate(BodyProfile(state.sex, age, height, weight, state.activity, state.goal))
        change {
            it.copy(
                energy = goals.energyKcal.toString(),
                protein = goals.protein.toString(),
                carbs = goals.carbs.toString(),
                fat = goals.fat.toString(),
            )
        }
    }

    fun save() {
        val state = _uiState.value
        val energy = state.energy.toIntOrNull()?.takeIf { it in 500..10_000 }
        val macros = listOf(state.protein, state.carbs, state.fat)
        val parsed = macros.map { text -> text.toIntOrNull()?.takeIf { it in 0..1_500 } }
        if (energy == null || macros.indices.any { macros[it].isNotBlank() && parsed[it] == null }) {
            _uiState.update { it.copy(invalidGoals = true) }
            return
        }
        store(DailyGoals(energy, parsed[0], parsed[1], parsed[2]))
    }

    fun remove() = store(null)

    private fun store(goals: DailyGoals?) {
        viewModelScope.launch {
            preferences.setGoals(goals)
            _uiState.update { it.copy(isFinished = true) }
        }
    }

    companion object {
        val Factory: ViewModelProvider.Factory = viewModelFactory {
            initializer { GoalsViewModel(caloriqApplication().container.userPreferencesRepository) }
        }
    }
}
