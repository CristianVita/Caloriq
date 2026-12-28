package com.caloriq.app.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PhotoEstimateTest {

    @Test
    fun readsAListSurroundedByTextAndCodeFences() {
        val foods = PhotoEstimate.parse(
            "Here you go:\n```json\n[{\"name\":\" Ceafă \",\"grams\":180,\"kcal_100g\":260,\"protein_100g\":25,\"carbs_100g\":0,\"fat_100g\":17}]\n```",
        )
        val food = foods.single()
        assertEquals("Ceafă", food.name)
        assertEquals(180.0, food.grams, 0.0)
        assertEquals(260.0, food.per100.energyKcal!!, 0.0)
        assertNull(food.per100.fiber)
    }

    @Test
    fun findsTheListAfterOtherBrackets() {
        val answer = "I looked at your [meal]. Here it is: [{\"name\":\"Orez [fiert]\",\"grams\":\"150\"}] Enjoy [1]."
        assertEquals("Orez [fiert]", PhotoEstimate.parse(answer).single().name)
    }

    @Test
    fun skipsImpossibleItems() {
        val foods = PhotoEstimate.parse(
            """[{"name":"","grams":10},{"name":"a","grams":0},{"name":"b","grams":50,"fat_100g":80,"protein_100g":40},
            {"name":"c","grams":50,"kcal_100g":5000}, "x"]""",
        )
        assertEquals(listOf("c"), foods.map { it.name })
        assertNull(foods.single().per100.energyKcal)
    }

    @Test
    fun otherTextGivesNothing() {
        assertTrue(PhotoEstimate.parse("This is a photo of my meal.").isEmpty())
        assertTrue(PhotoEstimate.parse("[not json]").isEmpty())
        assertTrue(PhotoEstimate.parse("").isEmpty())
    }
}
