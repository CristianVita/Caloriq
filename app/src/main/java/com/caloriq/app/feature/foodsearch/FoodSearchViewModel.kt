package com.caloriq.app.feature.foodsearch

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.repository.FoodCatalogRepository
import com.caloriq.app.core.model.Food
import com.caloriq.app.core.model.FoodLookupException
import com.caloriq.app.core.model.GenericFood
import com.caloriq.app.core.model.MeasureUnit
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.RemoteProduct
import com.caloriq.app.core.network.SearchText
import com.caloriq.app.core.ui.LookupFailure
import com.caloriq.app.core.ui.toFailure
import com.caloriq.app.di.caloriqApplication
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** One row of the result list: a saved food or an online product. */
data class FoodResult(
    val name: String,
    val brand: String?,
    val imageUrl: String?,
    val per100: NutritionFacts,
    val nutritionUnit: MeasureUnit?,
    val barcode: String?,
    val isSaved: Boolean,
    val sellsInRomania: Boolean,
    /** Set for saved foods; online products are opened by [barcode]. */
    val foodId: Long?,
    /** Set for bundled basic foods. */
    val genericId: String? = null,
)

enum class SearchPhase { IDLE, LOADING, DONE, FAILED }

data class FoodSearchUiState(
    val query: String = "",
    val saved: List<FoodResult> = emptyList(),
    val basic: List<FoodResult> = emptyList(),
    val online: List<FoodResult> = emptyList(),
    val phase: SearchPhase = SearchPhase.IDLE,
    val failure: LookupFailure? = null,
    /** The query is too short for an online search. */
    val tooShort: Boolean = false,
)

@OptIn(FlowPreview::class)
class FoodSearchViewModel(private val catalog: FoodCatalogRepository) : ViewModel() {

    private val query = MutableStateFlow("")
    private val retry = MutableStateFlow(0)
    private val _uiState = MutableStateFlow(FoodSearchUiState())
    val uiState: StateFlow<FoodSearchUiState> = _uiState.asStateFlow()

    init {
        // Saved foods answer instantly and work offline.
        viewModelScope.launch {
            query.collectLatest { text -> showSaved(text) }
        }
        // Online search waits for a pause in typing and ignores repeated identical queries.
        viewModelScope.launch {
            query.debounce(DEBOUNCE_MS).distinctUntilChanged().collectLatest { text -> searchOnline(text) }
        }
        viewModelScope.launch {
            retry.collectLatest { if (it > 0) searchOnline(query.value) }
        }
    }

    fun onQueryChange(text: String) {
        _uiState.update { it.copy(query = text) }
        query.value = text
    }

    fun retry() {
        retry.update { it + 1 }
    }

    private suspend fun showSaved(text: String) {
        val foods = catalog.searchLocal(text)
        // A basic food already saved is listed once, under the saved ones.
        val savedIds = foods.mapNotNull { it.externalId }.toSet()
        val basic = catalog.searchGeneric(text).filter { it.id !in savedIds }.map { it.toResult() }
        _uiState.update { it.copy(saved = foods.map { food -> food.toResult() }, basic = basic) }
    }

    private suspend fun searchOnline(text: String) {
        val trimmed = text.trim()
        if (!SearchText.isBarcode(trimmed) && SearchText.normalize(trimmed).length < MIN_ONLINE_QUERY) {
            _uiState.update {
                it.copy(online = emptyList(), phase = SearchPhase.IDLE, failure = null, tooShort = trimmed.isNotEmpty())
            }
            return
        }
        _uiState.update { it.copy(phase = SearchPhase.LOADING, failure = null, tooShort = false) }
        try {
            val savedBarcodes = _uiState.value.saved.mapNotNull { it.barcode }.toSet()
            val products = catalog.searchOnline(trimmed).filter { it.barcode !in savedBarcodes }
            _uiState.update { it.copy(online = products.map { p -> p.toResult() }, phase = SearchPhase.DONE) }
        } catch (e: FoodLookupException) {
            _uiState.update { it.copy(online = emptyList(), phase = SearchPhase.FAILED, failure = e.toFailure()) }
        }
    }

    companion object {
        const val DEBOUNCE_MS = 700L
        const val MIN_ONLINE_QUERY = 3

        fun factory(): ViewModelProvider.Factory = viewModelFactory {
            initializer { FoodSearchViewModel(caloriqApplication().container.foodCatalogRepository) }
        }
    }
}

private fun Food.toResult() = FoodResult(
    name = name, brand = brand, imageUrl = imageUrl, per100 = per100, nutritionUnit = nutritionUnit, barcode = barcode,
    isSaved = true, sellsInRomania = false, foodId = id,
)

private fun GenericFood.toResult() = FoodResult(
    name = nameRo, brand = nameEn, imageUrl = null, per100 = per100, nutritionUnit = MeasureUnit.GRAM, barcode = null,
    isSaved = false, sellsInRomania = false, foodId = null, genericId = id,
)

private fun RemoteProduct.toResult() = FoodResult(
    name = name, brand = brand, imageUrl = imageUrl, per100 = per100, nutritionUnit = nutritionUnit, barcode = barcode,
    isSaved = false, sellsInRomania = sellsInRomania, foodId = null,
)
