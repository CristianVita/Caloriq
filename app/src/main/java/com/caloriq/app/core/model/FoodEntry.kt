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
)
