package com.caloriq.app.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class MeasureUnitTest {
    private val g = MeasureUnit.GRAM
    private val ml = MeasureUnit.MILLILITER
    private val facts = NutritionFacts(energyKcal = 100.0, protein = 4.0, carbs = null, fat = 2.0, fiber = null)

    private fun entry(quantity: Double, unit: MeasureUnit, basis: MeasureUnit, density: Double? = null) = FoodEntry(
        id = 1, foodId = null, mealId = 1, foodName = "X", quantity = quantity, per100 = facts,
        source = FoodSource.MANUAL, quantityUnit = unit, nutritionUnit = basis, densityGPerMl = density,
    )

    @Test
    fun sameUnitNeedsNoDensity() {
        assertEquals(250.0, amountInBasis(250.0, ml, ml, null)!!, 0.0)
        assertEquals(250.0, entry(250.0, ml, ml).nutrition.energyKcal!!, 0.0)
    }

    @Test
    fun gramsAndMillilitresAreNotAssumedEqual() {
        assertNull(amountInBasis(100.0, g, ml, null))
        assertNull(amountInBasis(100.0, ml, g, 0.0))
        assertNull(entry(100.0, g, ml).nutrition.energyKcal)
    }

    @Test
    fun densityConvertsInBothDirections() {
        // 280 g of honey with 1.4 g/ml is 200 ml.
        assertEquals(200.0, amountInBasis(280.0, g, ml, 1.4)!!, 1e-9)
        assertEquals(280.0, amountInBasis(200.0, ml, g, 1.4)!!, 1e-9)
        assertEquals(200.0, entry(280.0, g, ml, 1.4).nutrition.energyKcal!!, 1e-9)
        assertNull(entry(280.0, g, ml, 1.4).nutrition.carbs)
    }
}
