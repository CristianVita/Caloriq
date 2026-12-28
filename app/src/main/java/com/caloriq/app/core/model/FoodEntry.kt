package com.caloriq.app.core.model

/**
 * One logged portion of food, belonging to a [Meal] (which owns the date and
 * time). Name, per-100 values, units and density are a snapshot taken when the
 * entry was saved, so later edits to the food do not change history.
 */
data class FoodEntry(
    val id: Long,
    val foodId: Long?,
    val mealId: Long,
    val foodName: String,
    /** Amount consumed, in [quantityUnit]. */
    val quantity: Double,
    /** Per 100 g or per 100 ml, according to [nutritionUnit]. */
    val per100: NutritionFacts,
    val source: FoodSource,
    val foodBrand: String? = null,
    val quantityUnit: MeasureUnit = MeasureUnit.GRAM,
    val nutritionUnit: MeasureUnit = MeasureUnit.GRAM,
    val densityGPerMl: Double? = null,
) {
    /** Nutrition for the logged quantity; all unknown if it cannot be converted to the reference unit. */
    val nutrition: NutritionFacts
        get() = amountInBasis(quantity, quantityUnit, nutritionUnit, densityGPerMl)
            ?.let(per100::scaledTo)
            ?: NutritionFacts(null, null, null, null, null)
}

/** What the user entered to create or update an entry. */
data class FoodEntryDraft(
    val foodName: String,
    val per100: NutritionFacts,
    val quantity: Double,
    val mealId: Long,
    /** Saved food this portion comes from; null creates or reuses a manual food. */
    val foodId: Long? = null,
    val brand: String? = null,
    val source: FoodSource = FoodSource.MANUAL,
    val quantityUnit: MeasureUnit = MeasureUnit.GRAM,
    val nutritionUnit: MeasureUnit = MeasureUnit.GRAM,
    val densityGPerMl: Double? = null,
)

/** A saved food as shown in search results and on the entry screen. */
data class Food(
    val id: Long,
    val name: String,
    val brand: String?,
    val per100: NutritionFacts,
    val source: FoodSource,
    val barcode: String?,
    val imageUrl: String?,
    val isCorrected: Boolean,
    /** Null when unknown; the user is asked before logging. */
    val nutritionUnit: MeasureUnit?,
    val densityGPerMl: Double?,
    /** Identifier in the source database, if any. */
    val externalId: String? = null,
)
