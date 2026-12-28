package com.caloriq.app.core.data

import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Runs against the list that ships with the app. */
class GenericFoodCatalogTest {

    private val text = File("src/main/assets/${GenericFoodCatalog.ASSET}").readText()
    private val catalog = GenericFoodCatalog { text }

    @Test
    fun everyLineHasPlausibleValuesAndAUniqueId() {
        val foods = GenericFoodCatalog.parse(text)
        assertTrue(foods.size > 150)
        assertEquals(foods.size, foods.map { it.id }.toSet().size)
        foods.forEach { food ->
            val f = food.per100
            assertTrue(food.nameRo, f.energyKcal!! in 0.0..902.0)
            assertTrue(food.nameRo, f.protein!! + f.carbs!! + f.fat!! <= 100.5)
        }
    }

    @Test
    fun searchesBothLanguagesWithoutDiacritics() = runBlocking {
        assertEquals("Ceafă de porc, la grătar", catalog.search("ceafa porc").first().nameRo)
        assertEquals("Ceafă de porc, la grătar", catalog.search("pork neck").first().nameRo)
        assertTrue(catalog.search("muraturi").isEmpty())
        assertTrue(catalog.search("murati").any { it.nameRo.startsWith("Castraveți murați") })
        // "ou" is a word start in "Ou, fiert" but not inside "shoulder" or "sour".
        val eggs = catalog.search("ou").map { it.nameRo }
        assertTrue("Albuș de ou" in eggs)
        assertTrue(eggs.toString(), eggs.all { name -> name.startsWith("Ou") || name.endsWith(" ou") })
    }

    @Test
    fun blankQueryListsNothing() = runBlocking {
        assertTrue(catalog.search("  ").isEmpty())
    }
}
