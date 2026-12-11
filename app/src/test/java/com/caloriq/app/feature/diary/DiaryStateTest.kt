package com.caloriq.app.feature.diary

import com.caloriq.app.core.model.FoodEntry
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.Meal
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.NutritionFacts
import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.LocalDate
import java.time.LocalTime

class DiaryStateTest {

    private val date = LocalDate.of(2026, 12, 11)
    private fun meal(id: Long, category: MealCategory, hour: Int, name: String? = null) =
        Meal(id, category, name, date, LocalTime.of(hour, 0))

    private val breakfast = meal(1, MealCategory.BREAKFAST, 8)
    private val snackA = meal(2, MealCategory.SNACK, 11)
    private val snackB = meal(3, MealCategory.SNACK, 16, name = "Post-workout")
    private val emptyDinner = meal(4, MealCategory.DINNER, 20)

    private fun entry(id: Long, mealId: Long, kcalPer100g: Double, grams: Double) = FoodEntry(
        id = id, foodId = null, mealId = mealId, foodName = "Food $id", quantityGrams = grams,
        per100g = NutritionFacts(kcalPer100g, 1.0, 1.0, 1.0, null), source = FoodSource.MANUAL,
    )

    @Test
    fun keepsMealsInGivenOrderIncludingSeveralSnacksAndEmptyMeals() {
        val state = buildState(
            date,
            listOf(breakfast, snackA, snackB, emptyDinner),
            listOf(entry(1, snackB.id, 100.0, 50.0), entry(2, breakfast.id, 200.0, 100.0), entry(3, snackB.id, 400.0, 25.0)),
        )
        assertEquals(listOf(breakfast, snackA, snackB, emptyDinner), state.sections.map { it.meal })
        assertEquals(0, state.sections[1].entries.size)
        assertEquals(150.0, state.sections[2].totals.energyKcal.value!!, 1e-9)
        assertEquals(350.0, state.totals.energyKcal.value!!, 1e-9)
    }
}
