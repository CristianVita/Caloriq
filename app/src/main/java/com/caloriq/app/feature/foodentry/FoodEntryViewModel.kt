package com.caloriq.app.feature.foodentry

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.core.model.Meal
import com.caloriq.app.di.caloriqApplication
import com.caloriq.app.navigation.FoodEntryRoute
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.time.Clock
import java.time.LocalDate
import java.time.LocalTime
import java.time.temporal.ChronoUnit

data class FoodEntryUiState(
    val isEditing: Boolean,
    val isLoading: Boolean,
    val form: FoodEntryForm = FoodEntryForm(),
    val errors: Map<FormField, FieldError> = emptyMap(),
    val meals: List<Meal> = emptyList(),
    val selectedMealId: Long? = null,
    val mealMissing: Boolean = false,
    val date: LocalDate,
    val time: LocalTime,
    val isSaving: Boolean = false,
    /** Saved or deleted: the screen should close. */
    val isFinished: Boolean = false,
)

class FoodEntryViewModel(
    private val route: FoodEntryRoute,
    private val repository: FoodLogRepository,
    clock: Clock = Clock.systemDefaultZone(),
) : ViewModel() {

    private val _uiState = MutableStateFlow(
        FoodEntryUiState(
            isEditing = route.entryId != null,
            isLoading = route.entryId != null,
            date = route.epochDay?.let(LocalDate::ofEpochDay) ?: LocalDate.now(clock),
            time = LocalTime.now(clock).truncatedTo(ChronoUnit.MINUTES),
        ),
    )
    val uiState: StateFlow<FoodEntryUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            repository.observeMeals().collect { meals ->
                _uiState.update { it.copy(meals = meals, selectedMealId = it.selectedMealId ?: meals.firstOrNull()?.id) }
            }
        }
        route.entryId?.let { id ->
            viewModelScope.launch {
                val entry = repository.getEntry(id)
                if (entry == null) {
                    _uiState.update { it.copy(isLoading = false, isFinished = true) }
                    return@launch
                }
                _uiState.update {
                    it.copy(
                        isLoading = false,
                        form = FoodEntryForm(
                            name = entry.foodName,
                            energyKcal = entry.per100g.energyKcal.toInputText(),
                            protein = entry.per100g.protein.toInputText(),
                            carbs = entry.per100g.carbs.toInputText(),
                            fat = entry.per100g.fat.toInputText(),
                            fiber = entry.per100g.fiber.toInputText(),
                            grams = entry.quantityGrams.toInputText(),
                        ),
                        selectedMealId = entry.mealId,
                        date = entry.date,
                        time = entry.time,
                    )
                }
            }
        }
    }

    /** Applies an edit and clears the errors of the fields it touched. */
    fun updateForm(vararg touched: FormField, transform: (FoodEntryForm) -> FoodEntryForm) {
        _uiState.update { state ->
            val cleared = touched.toSet() + FormField.MACROS
            state.copy(form = transform(state.form), errors = state.errors - cleared)
        }
    }

    fun selectMeal(id: Long) = _uiState.update { it.copy(selectedMealId = id, mealMissing = false) }

    fun selectDate(date: LocalDate) = _uiState.update { it.copy(date = date) }

    fun selectTime(time: LocalTime) = _uiState.update { it.copy(time = time) }

    fun save() {
        val state = _uiState.value
        if (state.isSaving || state.isLoading) return
        val validation = state.form.validate()
        val mealId = state.selectedMealId
        if (validation is FormValidation.Invalid || mealId == null) {
            _uiState.update {
                it.copy(
                    errors = (validation as? FormValidation.Invalid)?.errors.orEmpty(),
                    mealMissing = mealId == null,
                )
            }
            return
        }
        val entry = (validation as FormValidation.Valid).entry
        val draft = FoodEntryDraft(
            foodName = entry.name,
            per100g = entry.per100g,
            quantityGrams = entry.grams,
            mealId = mealId,
            date = state.date,
            time = state.time,
        )
        _uiState.update { it.copy(isSaving = true) }
        viewModelScope.launch {
            val id = route.entryId
            if (id == null) repository.logFood(draft) else repository.updateEntry(id, draft)
            _uiState.update { it.copy(isSaving = false, isFinished = true) }
        }
    }

    fun delete() {
        val id = route.entryId ?: return
        viewModelScope.launch {
            repository.deleteEntry(id)
            _uiState.update { it.copy(isFinished = true) }
        }
    }

    companion object {
        fun factory(route: FoodEntryRoute): ViewModelProvider.Factory = viewModelFactory {
            initializer { FoodEntryViewModel(route, caloriqApplication().container.foodLogRepository) }
        }
    }
}
