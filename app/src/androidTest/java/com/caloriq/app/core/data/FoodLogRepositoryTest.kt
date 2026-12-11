package com.caloriq.app.core.data

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.database.CaloriqDatabase
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.core.model.NutritionFacts
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.time.LocalDate
import java.time.LocalTime

@RunWith(AndroidJUnit4::class)
class FoodLogRepositoryTest {

    private lateinit var db: CaloriqDatabase
    private lateinit var repository: FoodLogRepository
    private val day = LocalDate.of(2026, 12, 11)

    @Before
    fun setUp() {
        val context = ApplicationProvider.getApplicationContext<Context>()
        db = Room.inMemoryDatabaseBuilder(context, CaloriqDatabase::class.java)
            .addCallback(CaloriqDatabase.defaultMealsCallback(context))
            .build()
        repository = FoodLogRepository(db)
    }

    @After
    fun tearDown() = db.close()

    private suspend fun firstMealId() = repository.observeMeals().first().first().id

    private suspend fun draft(name: String = "Oats", grams: Double = 40.0, date: LocalDate = day, fiber: Double? = null) =
        FoodEntryDraft(
            foodName = name,
            per100g = NutritionFacts(389.0, 16.9, 66.3, 6.9, fiber),
            quantityGrams = grams,
            mealId = firstMealId(),
            date = date,
            time = LocalTime.of(8, 30),
        )

    @Test
    fun seedsDefaultMealsInOrder() = runTest {
        assertEquals(4, repository.observeMeals().first().size)
    }

    @Test
    fun logsEntryAndReadsItBackWithUnknownFiber() = runTest {
        val id = repository.logFood(draft())
        val entry = repository.getEntry(id)!!
        assertEquals("Oats", entry.foodName)
        assertEquals(LocalTime.of(8, 30), entry.time)
        assertEquals(155.6, entry.nutrition.energyKcal!!, 1e-9)
        assertNull(entry.nutrition.fiber)
    }

    @Test
    fun identicalManualFoodIsReused() = runTest {
        val first = repository.getEntry(repository.logFood(draft()))!!
        val second = repository.getEntry(repository.logFood(draft(grams = 80.0)))!!
        assertEquals(first.foodId, second.foodId)
    }

    @Test
    fun entryKeepsHistoricalValuesWhenFoodChangesOrIsDeleted() = runTest {
        val id = repository.logFood(draft())
        val foodId = repository.getEntry(id)!!.foodId!!
        val sql = db.openHelper.writableDatabase
        sql.execSQL("UPDATE foods SET name = 'Changed', energy_kcal_100g = 1 WHERE id = ?", arrayOf<Any>(foodId))
        assertEquals("Oats", repository.getEntry(id)!!.foodName)
        assertEquals(389.0, repository.getEntry(id)!!.per100g.energyKcal!!, 0.0)

        sql.execSQL("DELETE FROM foods WHERE id = ?", arrayOf<Any>(foodId))
        val orphan = repository.getEntry(id)!!
        assertNull(orphan.foodId)
        assertEquals(389.0, orphan.per100g.energyKcal!!, 0.0)
    }

    @Test
    fun updateAndDeleteEntry() = runTest {
        val id = repository.logFood(draft())
        repository.updateEntry(id, draft(grams = 120.0, date = day.minusDays(1)))
        val updated = repository.getEntry(id)!!
        assertEquals(120.0, updated.quantityGrams, 0.0)
        assertEquals(day.minusDays(1), updated.date)

        repository.deleteEntry(id)
        assertNull(repository.getEntry(id))
    }

    @Test
    fun observesEntriesInInclusiveDateRange() = runTest {
        repository.logFood(draft(date = day.minusDays(1)))
        repository.logFood(draft(date = day))
        repository.logFood(draft(date = day.plusDays(1)))
        assertEquals(1, repository.observeEntries(day, day).first().size)
        assertEquals(3, repository.observeEntries(day.minusDays(1), day.plusDays(1)).first().size)
    }
}
