package com.caloriq.app.feature.foodentry

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.di.caloriqApplication
import com.caloriq.app.navigation.FoodEntryRoute
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class FoodEntryUiState(
    val isEditing: Boolean,
    val isLoading: Boolean,
    val form: FoodEntryForm = FoodEntryForm(),
    val errors: Map<FormField, FieldError> = emptyMap(),
    val isSaving: Boolean = false,
    /** Saved or deleted: the screen should close. */
    val isFinished: Boolean = false,
)

class FoodEntryViewModel(
    private val route: FoodEntryRoute,
    private val repository: FoodLogRepository,
) : ViewModel() {

    private var mealId: Long? = route.mealId

    private val _uiState = MutableStateFlow(
        FoodEntryUiState(isEditing = route.entryId != null, isLoading = route.entryId != null),
    )
    val uiState: StateFlow<FoodEntryUiState> = _uiState.asStateFlow()

    init {
        route.entryId?.let { id ->
            viewModelScope.launch {
                val entry = repository.getEntry(id)
                if (entry == null) {
                    _uiState.update { it.copy(isLoading = false, isFinished = true) }
                    return@launch
                }
                mealId = entry.mealId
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

    fun save() {
        val state = _uiState.value
        val mealId = mealId
        if (state.isSaving || state.isLoading || mealId == null) return
        val validation = state.form.validate()
        if (validation is FormValidation.Invalid) {
            _uiState.update { it.copy(errors = validation.errors) }
            return
        }
        val entry = (validation as FormValidation.Valid).entry
        val draft = FoodEntryDraft(
            foodName = entry.name,
            per100g = entry.per100g,
            quantityGrams = entry.grams,
            mealId = mealId,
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
