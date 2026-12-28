package com.caloriq.app.feature.foodentry

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.repository.FoodCatalogRepository
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.core.model.FoodLookupException
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.GenericFood
import com.caloriq.app.core.model.MeasureUnit
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.RemoteProduct
import com.caloriq.app.core.ui.LookupFailure
import com.caloriq.app.core.ui.toFailure
import com.caloriq.app.di.caloriqApplication
import com.caloriq.app.navigation.FoodEntryRoute
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** Origin details of an entry that does not come from a hand-typed food. */
data class ProductInfo(
    val brand: String?,
    val imageUrl: String?,
    val source: FoodSource,
    val isCorrected: Boolean,
)

data class FoodEntryUiState(
    val isEditing: Boolean,
    val isLoading: Boolean,
    val form: FoodEntryForm = FoodEntryForm(),
    val errors: Map<FormField, FieldError> = emptyMap(),
    val isSaving: Boolean = false,
    /** Saved or deleted: the screen should close. */
    val isFinished: Boolean = false,
    val product: ProductInfo? = null,
    /** The loaded food or entry came without any nutrition value. */
    val hasNoNutritionValues: Boolean = false,
    /** Barcode the new manual food will be saved with. */
    val newBarcode: String? = null,
    /** The product to log could not be loaded (offline, service error, unknown barcode). */
    val loadFailure: LookupFailure? = null,
)

class FoodEntryViewModel(
    private val route: FoodEntryRoute,
    private val repository: FoodLogRepository,
    private val catalog: FoodCatalogRepository,
) : ViewModel() {

    private var mealId: Long? = route.mealId
    private var foodId: Long? = route.foodId
    private var source = FoodSource.MANUAL
    private var remoteProduct: RemoteProduct? = null
    private var basicFood: GenericFood? = null

    private val _uiState = MutableStateFlow(
        FoodEntryUiState(
            isEditing = route.entryId != null,
            isLoading = route.entryId != null || route.foodId != null || route.barcode != null || route.genericId != null,
            newBarcode = route.newBarcode,
        ),
    )
    val uiState: StateFlow<FoodEntryUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            when {
                route.entryId != null -> loadEntry(route.entryId)
                route.foodId != null -> loadSavedFood(route.foodId)
                route.barcode != null -> loadProduct(route.barcode)
                route.genericId != null -> loadGeneric(route.genericId)
            }
        }
    }

    private suspend fun loadEntry(id: Long) {
        val entry = repository.getEntry(id)
        if (entry == null) {
            _uiState.update { it.copy(isLoading = false, isFinished = true) }
            return
        }
        mealId = entry.mealId
        source = entry.source
        // Only imported foods keep their link when edited; manual entries are re-matched on save.
        foodId = entry.foodId?.takeIf { entry.source != FoodSource.MANUAL }
        val food = entry.foodId?.let { catalog.getFood(it) }
        _uiState.update {
            it.copy(
                isLoading = false,
                form = entry.per100.toForm(entry.foodName, entry.nutritionUnit, entry.densityGPerMl).copy(
                    quantity = entry.quantity.toInputText(),
                    quantityUnit = entry.quantityUnit.takeIf { unit -> unit != entry.nutritionUnit },
                ),
                hasNoNutritionValues = entry.per100.isEmpty(),
                product = productInfo(entry.foodBrand, food?.imageUrl, entry.source, food?.isCorrected ?: false),
            )
        }
    }

    private suspend fun loadSavedFood(id: Long) {
        val food = catalog.getFood(id)
        if (food == null) {
            _uiState.update { it.copy(isLoading = false, loadFailure = LookupFailure.NOT_FOUND) }
            return
        }
        source = food.source
        // Saving must update this food, however the screen was reached.
        foodId = food.id
        _uiState.update {
            it.copy(
                isLoading = false,
                form = food.per100.toForm(food.name, food.nutritionUnit, food.densityGPerMl),
                hasNoNutritionValues = food.per100.isEmpty(),
                product = productInfo(food.brand, food.imageUrl, food.source, food.isCorrected),
            )
        }
    }

    /** A product from the online search, not saved yet. Saved copy wins (it may hold the user's corrections). */
    private suspend fun loadProduct(barcode: String) {
        catalog.getFoodByBarcode(barcode)?.let { return loadSavedFood(it.id) }
        val product = try {
            catalog.findOnline(barcode)
        } catch (e: FoodLookupException) {
            _uiState.update { it.copy(isLoading = false, loadFailure = e.toFailure()) }
            return
        }
        if (product == null) {
            _uiState.update { it.copy(isLoading = false, loadFailure = LookupFailure.NOT_FOUND) }
            return
        }
        remoteProduct = product
        source = FoodSource.OPEN_FOOD_FACTS
        _uiState.update {
            it.copy(
                isLoading = false,
                form = product.per100.toForm(product.name, product.nutritionUnit, density = null),
                hasNoNutritionValues = product.per100.isEmpty(),
                product = productInfo(product.brand, product.imageUrl, FoodSource.OPEN_FOOD_FACTS, false),
            )
        }
    }

    /** A bundled basic food. A saved copy wins, as for online products. */
    private suspend fun loadGeneric(id: String) {
        catalog.getFoodByExternalId(id)?.let { return loadSavedFood(it.id) }
        val food = catalog.getGeneric(id)
        if (food == null) {
            _uiState.update { it.copy(isLoading = false, loadFailure = LookupFailure.NOT_FOUND) }
            return
        }
        basicFood = food
        source = FoodSource.USDA
        _uiState.update {
            it.copy(
                isLoading = false,
                form = food.per100.toForm(food.nameRo, MeasureUnit.GRAM, density = null),
                product = productInfo(null, null, FoodSource.USDA, false),
            )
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
        if (state.isSaving || state.isLoading || mealId == null || state.loadFailure != null) return
        val validation = state.form.validate(requireCore = source == FoodSource.MANUAL)
        if (validation is FormValidation.Invalid) {
            _uiState.update { it.copy(errors = validation.errors) }
            return
        }
        val entry = (validation as FormValidation.Valid).entry
        val brand = state.product?.brand
        _uiState.update { it.copy(isSaving = true) }
        viewModelScope.launch {
            val id = route.entryId
            val newBarcode = route.newBarcode
            val linkedFoodId = if (newBarcode != null) {
                catalog.saveManualFood(newBarcode, entry.name, entry.per100, entry.nutritionUnit, entry.densityGPerMl)
            } else if (id == null && (source != FoodSource.MANUAL || foodId != null)) {
                // New portion of an imported or library food: store it (once) and keep any correction.
                catalog.saveFood(
                    foodId, remoteProduct, entry.name, brand, entry.per100,
                    entry.nutritionUnit, entry.densityGPerMl, basicFood,
                )
            } else {
                foodId
            }
            val draft = FoodEntryDraft(
                foodName = entry.name,
                per100 = entry.per100,
                quantity = entry.quantity,
                quantityUnit = entry.quantityUnit,
                nutritionUnit = entry.nutritionUnit,
                densityGPerMl = entry.densityGPerMl,
                mealId = mealId,
                foodId = linkedFoodId,
                brand = brand,
                source = source,
            )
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

    private fun productInfo(brand: String?, imageUrl: String?, source: FoodSource, corrected: Boolean) =
        if (source == FoodSource.MANUAL && brand == null) null else ProductInfo(brand, imageUrl, source, corrected)

    companion object {
        fun factory(route: FoodEntryRoute): ViewModelProvider.Factory = viewModelFactory {
            initializer {
                val container = caloriqApplication().container
                FoodEntryViewModel(route, container.foodLogRepository, container.foodCatalogRepository)
            }
        }
    }
}

private fun NutritionFacts.isEmpty() =
    listOf(energyKcal, protein, carbs, fat, fiber, saturatedFat, sugars, salt).all { it == null }

private fun NutritionFacts.toForm(name: String, unit: MeasureUnit?, density: Double?) = FoodEntryForm(
    name = name,
    energyKcal = energyKcal.toInputText(),
    protein = protein.toInputText(),
    carbs = carbs.toInputText(),
    fat = fat.toInputText(),
    fiber = fiber.toInputText(),
    saturatedFat = saturatedFat.toInputText(),
    sugars = sugars.toInputText(),
    salt = salt.toInputText(),
    nutritionUnit = unit,
    density = density.toInputText(),
)
