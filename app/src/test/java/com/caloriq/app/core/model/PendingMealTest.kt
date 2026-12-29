package com.caloriq.app.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.LocalTime

class PendingMealTest {

    @Test
    fun `every category and date survives the trip through a meal id`() {
        listOf(LocalDate.of(1969, 12, 31), LocalDate.of(1970, 1, 1), LocalDate.of(2026, 12, 29)).forEach { date ->
            MealCategory.entries.forEach { category ->
                val meal = PendingMeal(category, date)
                assertEquals(meal, PendingMeal.fromMealId(meal.toMealId()))
            }
        }
        assertTrue(PendingMeal(MealCategory.BREAKFAST, LocalDate.of(2026, 12, 29)).toMealId() < 0)
    }

    @Test
    fun `real meal ids are not pending`() {
        assertNull(PendingMeal.fromMealId(1))
    }

    @Test
    fun `category follows the time of day`() {
        assertEquals(MealCategory.BREAKFAST, PendingMeal.categoryAt(LocalTime.of(8, 0)))
        assertEquals(MealCategory.LUNCH, PendingMeal.categoryAt(LocalTime.of(13, 0)))
        assertEquals(MealCategory.SNACK, PendingMeal.categoryAt(LocalTime.of(17, 0)))
        assertEquals(MealCategory.DINNER, PendingMeal.categoryAt(LocalTime.of(20, 0)))
        assertEquals(MealCategory.SNACK, PendingMeal.categoryAt(LocalTime.of(2, 0)))
    }
}
