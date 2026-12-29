package com.caloriq.app.core.model

import java.time.LocalDate
import java.time.LocalTime

/**
 * "The [category] meal of [date]", which may not exist yet. It travels as a negative meal id, so
 * the add-food screens need no second route argument and no empty meal is created if the user
 * backs out. The repository finds or creates the meal when the first food is saved.
 */
data class PendingMeal(val category: MealCategory, val date: LocalDate) {

    fun toMealId(): Long = -((date.toEpochDay() + DAY_OFFSET) * SLOTS + category.ordinal + 1)

    companion object {
        private const val SLOTS = 10L

        /** Keeps ids negative for dates before 1970 too. */
        private const val DAY_OFFSET = 1_000_000L

        fun fromMealId(mealId: Long): PendingMeal? {
            if (mealId >= 0) return null
            val value = -mealId - 1
            val category = MealCategory.entries.getOrNull(Math.floorMod(value, SLOTS).toInt()) ?: return null
            return PendingMeal(category, LocalDate.ofEpochDay(Math.floorDiv(value, SLOTS) - DAY_OFFSET))
        }

        /** The meal usually eaten at [time]. */
        fun categoryAt(time: LocalTime): MealCategory = when (time.hour) {
            in 4..10 -> MealCategory.BREAKFAST
            in 11..15 -> MealCategory.LUNCH
            in 18..22 -> MealCategory.DINNER
            else -> MealCategory.SNACK
        }
    }
}
