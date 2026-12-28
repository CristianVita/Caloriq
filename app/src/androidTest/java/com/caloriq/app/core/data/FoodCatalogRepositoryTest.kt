package com.caloriq.app.core.data

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.caloriq.app.core.data.repository.FoodCatalogRepository
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.database.CaloriqDatabase
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.core.model.FoodLookupException
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.MeasureUnit
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.RemoteProduct
import com.caloriq.app.core.network.FoodDatabaseApi
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.time.LocalDate
import java.time.LocalTime

@RunWith(AndroidJUnit4::class)
class FoodCatalogRepositoryTest {

    private class FakeApi : FoodDatabaseApi {
        var searchCalls = 0
        var barcodeCalls = 0
        var failure: FoodLookupException? = null
        var romanian = emptyList<RemoteProduct>()
        var world = emptyList<RemoteProduct>()

        override suspend fun search(text: String, romaniaOnly: Boolean, limit: Int): List<RemoteProduct> {
            searchCalls++
            failure?.let { throw it }
            return if (romaniaOnly) romanian else world
        }

        override suspend fun findByBarcode(barcode: String): RemoteProduct? {
            barcodeCalls++
            failure?.let { throw it }
            return (romanian + world).firstOrNull { it.barcode == barcode }
        }
    }

    private val facts = NutritionFacts(64.0, 3.3, 4.8, 3.5, null, saturatedFat = 2.3, sugars = 4.8, salt = 0.1)
    private fun product(code: String, name: String, ro: Boolean) =
        RemoteProduct(code, name, "Brand", "https://x/$code.jpg", facts, ro, MeasureUnit.GRAM)

    private lateinit var db: CaloriqDatabase
    private lateinit var api: FakeApi
    private lateinit var catalog: FoodCatalogRepository
    private lateinit var log: FoodLogRepository

    @Before
    fun setUp() {
        val context = ApplicationProvider.getApplicationContext<Context>()
        db = Room.inMemoryDatabaseBuilder(context, CaloriqDatabase::class.java).build()
        api = FakeApi()
        catalog = FoodCatalogRepository(db, api, GenericFoodCatalog { "1\tCeafă de porc\tPork neck\t259\t25.6\t0\t16.6\t0\t\t\t\tPork" })
        log = FoodLogRepository(db)
    }

    @After
    fun tearDown() = db.close()

    @Test
    fun romanianProductsComeFirstWithoutDuplicates() = runTest {
        val a = product("1", "Lapte RO", ro = true)
        val b = product("2", "Milk DE", ro = false)
        api.romanian = listOf(a)
        api.world = listOf(b, a, product("3", "Lapte FR-RO", ro = true))
        val results = catalog.searchOnline("lapte")
        assertEquals(listOf("1", "3", "2"), results.map { it.barcode })
    }

    @Test
    fun repeatedQueriesAreServedFromCache() = runTest {
        api.world = listOf(product("1", "Lapte", ro = false))
        catalog.searchOnline("Lapte")
        catalog.searchOnline("  lapte ")
        assertEquals(2, api.searchCalls) // one Romanian + one international request, once
        // The product screen reuses what the search returned.
        assertNotNull(catalog.findOnline("1"))
        assertEquals(0, api.barcodeCalls)
    }

    @Test
    fun shortQueriesDoNotUseTheNetwork() = runTest {
        assertTrue(catalog.searchOnline("la").isEmpty())
        assertEquals(0, api.searchCalls)
    }

    @Test
    fun barcodeQueryLooksUpTheProduct() = runTest {
        api.world = listOf(product("5941355000688", "Lapte", ro = true))
        assertEquals("Lapte", catalog.searchOnline("5941355000688").single().name)
        assertTrue(catalog.searchOnline("5941355000000").isEmpty())
    }

    @Test
    fun offlineFailsOnlyTheOnlineSearchAndSavedFoodsStillWork() = runTest {
        val p = product("1", "Brânză proaspătă", ro = true)
        api.romanian = listOf(p)
        val id = catalog.saveFood(null, p, p.name, p.brand, p.per100, MeasureUnit.GRAM, null)

        api.failure = FoodLookupException.NoConnection(java.io.IOException("offline"))
        try {
            catalog.searchOnline("branza")
            fail("expected NoConnection")
        } catch (e: FoodLookupException.NoConnection) {
            // expected
        }
        // Diacritics-insensitive local search, no network involved.
        assertEquals(id, catalog.searchLocal("branza").single().id)
        assertEquals(id, catalog.searchLocal("1").let { catalog.getFoodByBarcode("1")!!.id })
    }

    @Test
    fun rateLimitPausesFurtherRequests() = runTest {
        api.failure = FoodLookupException.RateLimited()
        try { catalog.searchOnline("lapte") } catch (_: FoodLookupException.RateLimited) {}
        val calls = api.searchCalls
        api.failure = null
        try {
            catalog.searchOnline("iaurt")
            fail("expected RateLimited")
        } catch (_: FoodLookupException.RateLimited) {}
        assertEquals(calls, api.searchCalls)
    }

    @Test
    fun savingTheSameBarcodeTwiceKeepsOneFood() = runTest {
        val p = product("1", "Lapte", ro = true)
        val first = catalog.saveFood(null, p, p.name, p.brand, p.per100, MeasureUnit.GRAM, null)
        val second = catalog.saveFood(null, p, p.name, p.brand, p.per100, MeasureUnit.GRAM, null)
        assertEquals(first, second)
        assertEquals(1, catalog.searchLocal("").size)
        val food = catalog.getFood(first)!!
        assertEquals(FoodSource.OPEN_FOOD_FACTS, food.source)
        assertFalse(food.isCorrected)
        assertEquals(0.1, food.per100.salt!!, 0.0)
    }

    @Test
    fun correctionIsKeptForReuseButNeverChangesLoggedHistory() = runTest {
        val p = product("1", "Lapte", ro = true)
        val mealId = log.createMeal(MealDraft(MealCategory.BREAKFAST, null, LocalDate.of(2026, 12, 11), LocalTime.of(8, 0)))

        // First log with the original values.
        val foodId = catalog.saveFood(null, p, p.name, p.brand, p.per100, MeasureUnit.GRAM, null)
        log.logFood(FoodEntryDraft("Lapte", p.per100, 200.0, mealId, foodId, p.brand, FoodSource.OPEN_FOOD_FACTS))

        // The user corrects the calories and logs again.
        val fixed = p.per100.copy(energyKcal = 70.0)
        assertEquals(foodId, catalog.saveFood(foodId, null, "Lapte", p.brand, fixed, MeasureUnit.GRAM, null))
        log.logFood(FoodEntryDraft("Lapte", fixed, 100.0, mealId, foodId, p.brand, FoodSource.OPEN_FOOD_FACTS))

        val food = catalog.getFood(foodId)!!
        assertTrue(food.isCorrected)
        assertEquals(70.0, food.per100.energyKcal!!, 0.0)
        val entries = log.observeEntries(LocalDate.of(2026, 12, 11), LocalDate.of(2026, 12, 11)).first()
        assertEquals(listOf(64.0, 70.0), entries.map { it.per100.energyKcal }.sortedBy { it })
        assertTrue(entries.all { it.source == FoodSource.OPEN_FOOD_FACTS && it.foodBrand == "Brand" })
        assertEquals(2.3, entries.first().per100.saturatedFat!!, 0.0)
    }

    @Test
    fun millilitreFoodAndDensityAreSavedAndSnapshotted() = runTest {
        val p = product("1", "Lapte", ro = true).copy(nutritionUnit = null)
        val day = LocalDate.of(2026, 12, 13)
        val mealId = log.createMeal(MealDraft(MealCategory.BREAKFAST, null, day, LocalTime.of(8, 0)))

        // The unit was unknown; choosing it is not a correction.
        val foodId = catalog.saveFood(null, p, p.name, p.brand, p.per100, MeasureUnit.MILLILITER, 1.03)
        val food = catalog.getFood(foodId)!!
        assertEquals(MeasureUnit.MILLILITER, food.nutritionUnit)
        assertFalse(food.isCorrected)

        log.logFood(
            FoodEntryDraft(
                "Lapte", p.per100, 206.0, mealId, foodId, p.brand, FoodSource.OPEN_FOOD_FACTS,
                MeasureUnit.GRAM, MeasureUnit.MILLILITER, 1.03,
            ),
        )
        // Adding a density to a saved food is not a correction either.
        catalog.saveFood(foodId, null, "Lapte", p.brand, p.per100, MeasureUnit.MILLILITER, null)
        val other = catalog.saveFood(null, product("2", "Suc", ro = true), "Suc", "Brand", p.per100, MeasureUnit.GRAM, null)
        catalog.saveFood(other, null, "Suc", "Brand", p.per100, MeasureUnit.GRAM, 1.05)
        assertFalse(catalog.getFood(other)!!.isCorrected)
        // Changing the food later leaves the logged entry as it was.
        catalog.saveFood(foodId, null, "Lapte", p.brand, p.per100, MeasureUnit.GRAM, null)
        val entry = log.observeEntries(day, day).first().single()
        assertEquals(MeasureUnit.GRAM, entry.quantityUnit)
        assertEquals(MeasureUnit.MILLILITER, entry.nutritionUnit)
        assertEquals(206.0, entry.quantity, 0.0)
        assertEquals(128.0, entry.nutrition.energyKcal!!, 1e-9) // 206 g / 1.03 = 200 ml of 64 kcal per 100 ml
    }

    @Test
    fun identicalManualFoodsPerGramAndPerMillilitreStaySeparate() = runTest {
        val mealId = log.createMeal(MealDraft(MealCategory.LUNCH, null, LocalDate.of(2026, 12, 13), LocalTime.of(13, 0)))
        val draft = FoodEntryDraft("Soup", facts, 100.0, mealId)
        log.logFood(draft)
        log.logFood(draft.copy(quantityUnit = MeasureUnit.MILLILITER, nutritionUnit = MeasureUnit.MILLILITER))
        assertEquals(2, catalog.searchLocal("soup").size)
    }

    @Test
    fun manualFoodWithBarcodeIsFoundByTheNextScan() = runTest {
        val id = catalog.saveManualFood("0036000291452", "Cereal", facts, MeasureUnit.GRAM, null)
        assertEquals(id, catalog.getFoodByBarcode("0036000291452")!!.id)
        assertEquals(id, catalog.getFoodByBarcode("036000291452")!!.id)
        assertEquals(FoodSource.MANUAL, catalog.getFood(id)!!.source)
        // Saving the same barcode again updates the food instead of adding one.
        assertEquals(id, catalog.saveManualFood("0036000291452", "Cereals", facts, MeasureUnit.GRAM, null))
        assertEquals("Cereals", catalog.searchLocal("").single().name)
        assertFalse(catalog.getFood(id)!!.isCorrected)
    }

    @Test
    fun savedFoodsAreListedMostRecentFirstAndMatchBrand() = runTest {
        val a = product("1", "Iaurt", ro = true)
        val b = product("2", "Lapte", ro = true).copy(brand = "Zuzu")
        catalog.saveFood(null, a, a.name, a.brand, a.per100, MeasureUnit.GRAM, null)
        catalog.saveFood(null, b, b.name, b.brand, b.per100, MeasureUnit.GRAM, null)
        assertEquals(listOf("Lapte", "Iaurt"), catalog.searchLocal("").map { it.name })
        assertEquals(listOf("Lapte"), catalog.searchLocal("ZUZU").map { it.name })
        assertNull(catalog.getFoodByBarcode("999"))
    }

    @Test
    fun photoEstimateIsLoggedWithoutBecomingASavedFood() = runTest {
        val meal = log.createMeal(MealDraft(MealCategory.LUNCH, null, LocalDate.of(2026, 12, 29), LocalTime.NOON))
        val id = log.logFood(
            FoodEntryDraft("Ceafa", facts, 180.0, meal, source = FoodSource.AI_ESTIMATE),
        )
        val entry = log.getEntry(id)!!
        assertEquals(FoodSource.AI_ESTIMATE, entry.source)
        assertNull(entry.foodId)
        assertTrue(catalog.searchLocal("").isEmpty())
    }

    @Test
    fun basicFoodIsSavedOnce() = runTest {
        val basic = catalog.searchGeneric("ceafa").single()
        val id = catalog.saveFood(null, null, basic.nameRo, null, basic.per100, MeasureUnit.GRAM, null, basic)
        assertEquals(id, catalog.saveFood(null, null, basic.nameRo, null, basic.per100, MeasureUnit.GRAM, null, basic))
        val saved = catalog.getFoodByExternalId(basic.id)!!
        assertEquals(FoodSource.USDA, saved.source)
        assertFalse(saved.isCorrected)
        assertEquals(1, catalog.searchLocal("").size)
    }
}
