package com.caloriq.app.core.model

/**
 * One logged portion of food, belonging to a [Meal] (which owns the date and
 * time). Name and per-100 g values are a snapshot taken when the entry was
 * saved, so later edits to the food do not change history.
 */
data class FoodEntry(
    val id: Long,
    val foodId: Long?,
    val mealId: Long,
    val foodName: String,
    val quantityGrams: Double,
    val per100g: NutritionFacts,
    val source: FoodSource,
    val foodBrand: String? = null,
) {
    /** Nutrition for the logged quantity. */
    val nutrition: NutritionFacts
        get() = per100g.scaledTo(quantityGrams)
}

/** What the user entered to create or update an entry. */
data class FoodEntryDraft(
    val foodName: String,
    val per100g: NutritionFacts,
    val quantityGrams: Double,
    val mealId: Long,
    /** Saved food this portion comes from; null creates or reuses a manual food. */
    val foodId: Long? = null,
    val brand: String? = null,
    val source: FoodSource = FoodSource.MANUAL,
)

/** A saved food as shown in search results and on the entry screen. */
data class Food(
    val id: Long,
    val name: String,
    val brand: String?,
    val per100g: NutritionFacts,
    val source: FoodSource,
    val barcode: String?,
    val imageUrl: String?,
    val isCorrected: Boolean,
)
