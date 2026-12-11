package com.caloriq.app.core.model

import java.time.LocalDate
import java.time.LocalTime

/**
 * One logged portion of food. Name and per-100 g values are a snapshot taken
 * when the entry was saved, so later edits to the food do not change history.
 */
data class FoodEntry(
    val id: Long,
    val foodId: Long?,
    val mealId: Long,
    val date: LocalDate,
    val time: LocalTime,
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
    val date: LocalDate,
    val time: LocalTime,
)
