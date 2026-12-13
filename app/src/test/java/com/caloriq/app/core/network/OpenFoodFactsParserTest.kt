package com.caloriq.app.core.network

import com.caloriq.app.core.model.MeasureUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class OpenFoodFactsParserTest {

    @Test
    fun parsesSearchHitWithAllNutrients() {
        val body = """
            {"hits":[{"code":"5941355000688","brands":["xx:zuzu","Other"],"countries":["en:romania"],
            "product_name":"Lapte integral 3,5%","image_small_url":"https://images.openfoodfacts.org/a.jpg",
            "nutriments":{"energy-kcal_100g":64,"proteins_100g":3.3,"carbohydrates_100g":4.8,"fat_100g":3.5,
            "fiber_100g":0,"saturated-fat_100g":2.3,"sugars_100g":4.8,"salt_100g":0.1}}],"count":1}
        """
        val product = OpenFoodFactsParser.parseSearch(body).single()
        assertEquals("5941355000688", product.barcode)
        assertEquals("Lapte integral 3,5%", product.name)
        assertEquals("zuzu", product.brand)
        assertTrue(product.sellsInRomania)
        assertEquals("https://images.openfoodfacts.org/a.jpg", product.imageUrl)
        with(product.per100) {
            assertEquals(64.0, energyKcal!!, 0.0)
            assertEquals(3.3, protein!!, 0.0)
            assertEquals(0.0, fiber!!, 0.0) // a real zero is kept, it is not "unknown"
            assertEquals(2.3, saturatedFat!!, 0.0)
            assertEquals(4.8, sugars!!, 0.0)
            assertEquals(0.1, salt!!, 0.0)
        }
    }

    @Test
    fun skipsHitsWithoutNameOrCode() {
        val body = """{"hits":[{"code":"1","product_name":" "},{"product_name":"x"},{"code":"2","product_name":"Ok"}]}"""
        assertEquals(listOf("2"), OpenFoodFactsParser.parseSearch(body).map { it.barcode })
    }

    @Test
    fun missingNutrimentsStayUnknown() {
        val product = OpenFoodFactsParser.parseSearch("""{"hits":[{"code":"2","product_name":"Ok"}]}""").single()
        assertNull(product.per100.energyKcal)
        assertNull(product.per100.protein)
        assertNull(product.brand)
        assertNull(product.imageUrl)
        assertFalse(product.sellsInRomania)
    }

    @Test
    fun convertsKilojoulesAndSodiumWhenDirectValuesAreMissing() {
        val body = """{"hits":[{"code":"3","product_name":"X","nutriments":
            {"energy-kj_100g":1046,"sodium_100g":0.4,"proteins_100g":"7.5"}}]}"""
        val facts = OpenFoodFactsParser.parseSearch(body).single().per100
        assertEquals(250.0, facts.energyKcal!!, 0.1)
        assertEquals(1.0, facts.salt!!, 0.0001)
        assertEquals(7.5, facts.protein!!, 0.0) // numbers sent as strings are accepted
    }

    @Test
    fun implausibleValuesBecomeUnknown() {
        val body = """{"hits":[{"code":"4","product_name":"X","nutriments":
            {"energy-kcal_100g":5000,"fat_100g":250,"proteins_100g":-3,"carbohydrates_100g":12}}]}"""
        val facts = OpenFoodFactsParser.parseSearch(body).single().per100
        assertNull(facts.energyKcal)
        assertNull(facts.fat)
        assertNull(facts.protein)
        assertEquals(12.0, facts.carbs!!, 0.0)
    }

    @Test
    fun onlyHttpsImagesAreAccepted() {
        val body = """{"hits":[{"code":"5","product_name":"X","image_small_url":"http://insecure/a.jpg"}]}"""
        assertNull(OpenFoodFactsParser.parseSearch(body).single().imageUrl)
    }

    @Test
    fun referenceUnitIsReadOnlyWhenTheFieldsAgree() {
        fun unit(fields: String) = OpenFoodFactsParser.parseSearch(
            """{"hits":[{"code":"9","product_name":"X"$fields}]}""",
        ).single().nutritionUnit
        assertEquals(MeasureUnit.MILLILITER, unit(""","nutrition_data_per":"100ml","product_quantity_unit":"ml""""))
        assertEquals(MeasureUnit.MILLILITER, unit(""","product_quantity_unit":"ml""""))
        assertEquals(MeasureUnit.MILLILITER, unit(""","nutrition_data_per":"100ml""""))
        assertEquals(MeasureUnit.GRAM, unit(""","nutrition_data_per":"100g","product_quantity_unit":"g""""))
        // "100g" is also the database default, so it proves nothing on its own.
        assertNull(unit(""","nutrition_data_per":"100g""""))
        assertNull(unit(""","nutrition_data_per":"100g","product_quantity_unit":"ml""""))
        assertNull(unit(""","nutrition_data_per":"100ml","product_quantity_unit":"g""""))
        assertNull(unit(""))
    }

    @Test
    fun parsesProductResponseAndNotFound() {
        val found = """{"code":"7","status":1,"product":{"code":"7","product_name":"Almette","brands":"Almette, Hochland",
            "countries_tags":["en:france","en:romania"],"image_front_small_url":"https://x/y.jpg",
            "nutriments":{"energy-kcal_100g":258}}}"""
        val product = OpenFoodFactsParser.parseProductResponse(found)!!
        assertEquals("Almette", product.brand)
        assertTrue(product.sellsInRomania)
        assertEquals(258.0, product.per100.energyKcal!!, 0.0)
        assertNull(OpenFoodFactsParser.parseProductResponse("""{"code":"8","status":0,"status_verbose":"product not found"}"""))
    }
}
