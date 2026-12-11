package com.caloriq.app.feature.diary

import com.caloriq.app.core.model.FoodEntry
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.Meal
import com.caloriq.app.core.model.NutritionFacts
import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.LocalDate
import java.time.LocalTime

class DiaryStateTest {

    private val date = LocalDate.of(2026, 12, 11)
    private val breakfast = Meal(1, "Breakfast", 0)
    private val lunch = Meal(2, "Lunch", 1)
    private val snack = Meal(3, "Snack", 2)

    private fun entry(id: Long, mealId: Long, kcalPer100g: Double, grams: Double) = FoodEntry(
        id = id, foodId = null, mealId = mealId, date = date, time = LocalTime.NOON,
        foodName = "Food $id", quantityGrams = grams,
        per100g = NutritionFacts(kcalPer100g, 1.0, 1.0, 1.0, null), source = FoodSource.MANUAL,
    )

    @Test
    fun groupsEntriesByMealInMealOrderAndSkipsEmptyMeals() {
        val state = buildState(
            date,
            listOf(breakfast, lunch, snack),
            listOf(entry(1, snack.id, 100.0, 50.0), entry(2, breakfast.id, 200.0, 100.0), entry(3, snack.id, 400.0, 25.0)),
        )
        assertEquals(listOf(breakfast, snack), state.sections.map { it.meal })
        assertEquals(150.0, state.sections[1].totals.energyKcal.value!!, 1e-9)
        assertEquals(350.0, state.totals.energyKcal.value!!, 1e-9)
    }
}
