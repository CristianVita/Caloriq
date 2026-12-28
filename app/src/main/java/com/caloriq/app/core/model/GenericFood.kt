package com.caloriq.app.core.model

/** A basic food from the bundled list; values are per 100 g. */
data class GenericFood(
    /** Stable identifier, "usda:<FoodData Central id>". */
    val id: String,
    val nameRo: String,
    val nameEn: String,
    val per100: NutritionFacts,
)
