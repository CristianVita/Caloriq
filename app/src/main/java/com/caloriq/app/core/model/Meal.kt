package com.caloriq.app.core.model

import java.time.LocalDate
import java.time.LocalTime

/** Default meal categories. Stored by name, so never rename a constant. */
enum class MealCategory { BREAKFAST, LUNCH, DINNER, SNACK, OTHER }

/**
 * A meal logged on a specific date and time, holding its own list of foods.
 * A day can have any number of meals. [customName] overrides the category
 * label when set.
 */
data class Meal(
    val id: Long,
    val category: MealCategory,
    val customName: String?,
    val date: LocalDate,
    val time: LocalTime,
)

/** What the user entered to create or update a meal. */
data class MealDraft(
    val category: MealCategory,
    val customName: String?,
    val date: LocalDate,
    val time: LocalTime,
)
