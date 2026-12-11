package com.caloriq.app.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class NutritionFactsTest {

    private val oats = NutritionFacts(energyKcal = 389.0, protein = 16.9, carbs = 66.3, fat = 6.9, fiber = 10.6)

    @Test
    fun scalesPer100gValuesToPortion() {
        val portion = oats.scaledTo(40.0)
        assertEquals(155.6, portion.energyKcal!!, 1e-9)
        assertEquals(6.76, portion.protein!!, 1e-9)
        assertEquals(26.52, portion.carbs!!, 1e-9)
        assertEquals(2.76, portion.fat!!, 1e-9)
        assertEquals(4.24, portion.fiber!!, 1e-9)
    }

    @Test
    fun unknownValueStaysUnknownWhenScaled() {
        assertNull(oats.copy(fiber = null).scaledTo(250.0).fiber)
    }

    @Test
    fun totalsMarkIncompleteWhenAnyValueUnknown() {
        val totals = NutritionTotals.of(listOf(oats.scaledTo(100.0), oats.copy(fiber = null).scaledTo(100.0)))
        assertEquals(778.0, totals.energyKcal.value!!, 1e-9)
        assertTrue(totals.energyKcal.isComplete)
        assertEquals(10.6, totals.fiber.value!!, 1e-9)
        assertFalse(totals.fiber.isComplete)
    }

    @Test
    fun totalIsUnknownWhenAllValuesUnknown() {
        val totals = NutritionTotals.of(listOf(oats.copy(fiber = null)))
        assertNull(totals.fiber.value)
        assertFalse(totals.fiber.isComplete)
    }

    @Test
    fun emptyListTotalsAreZero() {
        val totals = NutritionTotals.of(emptyList())
        assertEquals(0.0, totals.energyKcal.value!!, 0.0)
        assertTrue(totals.energyKcal.isComplete)
    }
}
