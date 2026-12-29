package com.caloriq.app.feature.diary

import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.NutritionTotals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class MacroSharesTest {
    private fun totals(vararg macros: Triple<Double?, Double?, Double?>) = NutritionTotals.of(
        macros.map { (protein, carbs, fat) -> NutritionFacts(null, protein, carbs, fat, null) },
    )

    @Test
    fun sharesAreByEnergy() {
        // 36 + 36 + 72 kcal.
        assertEquals(MacroShares(25, 25, 50), macroShares(totals(Triple(9.0, 9.0, 8.0))))
    }

    @Test
    fun roundedSharesAddUpToHundred() {
        val shares = macroShares(totals(Triple(9.0, 9.0, 4.0)))!!
        assertEquals(100, shares.protein + shares.carbs + shares.fat)
    }

    @Test
    fun unknownOrEmptyMacrosGiveNoSplit() {
        assertNull(macroShares(totals(Triple(1.0, 1.0, 1.0), Triple(1.0, null, 1.0))))
        assertNull(macroShares(totals(Triple(0.0, 0.0, 0.0))))
    }
}
