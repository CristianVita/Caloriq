package com.caloriq.app.feature.photomeal

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.PhotoEstimate
import com.caloriq.app.di.caloriqApplication
import com.caloriq.app.feature.foodentry.MAX_PORTION
import com.caloriq.app.feature.foodentry.parseDecimal
import com.caloriq.app.feature.foodentry.toInputText
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** One proposed food; the user may correct the name and the weight. */
data class ProposedFood(val name: String, val grams: String, val per100: NutritionFacts) {
    val validGrams: Double? get() = parseDecimal(grams)?.takeIf { it > 0 && it <= MAX_PORTION }
    val isValid: Boolean get() = name.isNotBlank() && validGrams != null
}

data class PhotoMealUiState(
    val foods: List<ProposedFood> = emptyList(),
    /** The pasted text held no usable food list. */
    val unreadableAnswer: Boolean = false,
    val isSaving: Boolean = false,
    val isFinished: Boolean = false,
)

class PhotoMealViewModel(private val mealId: Long, private val repository: FoodLogRepository) : ViewModel() {

    private val _uiState = MutableStateFlow(PhotoMealUiState())
    val uiState: StateFlow<PhotoMealUiState> = _uiState.asStateFlow()

    fun readAnswer(answer: String) {
        val foods = PhotoEstimate.parse(answer).map { ProposedFood(it.name, it.grams.toInputText(), it.per100) }
        _uiState.update {
            if (foods.isEmpty()) it.copy(unreadableAnswer = true) else it.copy(foods = foods, unreadableAnswer = false)
        }
    }

    fun change(index: Int, food: ProposedFood) {
        _uiState.update { it.copy(foods = it.foods.toMutableList().apply { set(index, food) }) }
    }

    fun remove(index: Int) {
        _uiState.update { it.copy(foods = it.foods.filterIndexed { i, _ -> i != index }) }
    }

    fun save() {
        val state = _uiState.value
        if (state.isSaving || state.foods.isEmpty() || !state.foods.all { it.isValid }) return
        _uiState.update { it.copy(isSaving = true) }
        viewModelScope.launch {
            state.foods.forEach { food ->
                repository.logFood(
                    FoodEntryDraft(
                        foodName = food.name.trim(),
                        per100 = food.per100,
                        quantity = food.validGrams!!,
                        mealId = mealId,
                        source = FoodSource.AI_ESTIMATE,
                    ),
                )
            }
            _uiState.update { it.copy(isSaving = false, isFinished = true) }
        }
    }

    companion object {
        fun factory(mealId: Long): ViewModelProvider.Factory = viewModelFactory {
            initializer { PhotoMealViewModel(mealId, caloriqApplication().container.foodLogRepository) }
        }
    }
}
