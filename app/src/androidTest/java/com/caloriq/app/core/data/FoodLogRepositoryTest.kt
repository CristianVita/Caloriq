package com.caloriq.app.core.data

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.database.CaloriqDatabase
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.MealTarget
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.PendingMeal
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
        db = Room.inMemoryDatabaseBuilder(context, CaloriqDatabase::class.java).build()
        repository = FoodLogRepository(db)
    }

    @After
    fun tearDown() = db.close()

    private suspend fun meal(
        category: MealCategory = MealCategory.BREAKFAST,
        date: LocalDate = day,
        time: LocalTime = LocalTime.of(8, 30),
        name: String? = null,
    ) = repository.createMeal(MealDraft(category, name, date, time))

    private fun draft(mealId: Long, name: String = "Oats", grams: Double = 40.0, fiber: Double? = null) =
        FoodEntryDraft(
            foodName = name,
            per100 = NutritionFacts(389.0, 16.9, 66.3, 6.9, fiber),
            quantity = grams,
            mealId = mealId,
        )

    @Test
    fun movesEntryToAMealOnAnotherDay() = runTest {
        val from = meal()
        val to = meal(MealCategory.LUNCH, day.plusDays(1))
        val id = repository.logFood(draft(from))
        repository.moveEntry(id, MealTarget.Existing(to))
        assertEquals(to, repository.getEntry(id)!!.mealId)
        assertEquals(0, repository.observeEntries(day, day).first().size)
    }

    @Test
    fun copiesEntryIntoANewMealAndKeepsTheOriginal() = runTest {
        val from = meal()
        val id = repository.logFood(draft(from))
        val next = day.plusDays(1)
        repository.copyEntry(id, MealTarget.New(MealDraft(MealCategory.DINNER, null, next, LocalTime.of(19, 0))))
        val copy = repository.observeEntries(next, next).first().single()
        assertEquals("Oats", copy.foodName)
        assertEquals(40.0, copy.quantity, 0.0)
        assertEquals(from, repository.getEntry(id)!!.mealId)
    }

    @Test
    fun pendingMealIsCreatedOnceAndReused() = runTest {
        val pending = PendingMeal(MealCategory.LUNCH, day).toMealId()
        repository.logFood(draft(pending))
        repository.logFood(draft(pending, name = "Milk"))
        val lunch = repository.observeMeals(day, day).first().single()
        assertEquals(MealCategory.LUNCH, lunch.category)
        assertEquals(listOf(lunch.id, lunch.id), repository.observeEntries(day, day).first().map { it.mealId })
    }

    @Test
    fun startsWithNoMeals() = runTest {
        assertEquals(0, repository.observeMeals(day, day).first().size)
    }

    @Test
    fun logsEntryAndReadsItBackWithUnknownFiber() = runTest {
        val id = repository.logFood(draft(meal()))
        val entry = repository.getEntry(id)!!
        assertEquals("Oats", entry.foodName)
        assertEquals(155.6, entry.nutrition.energyKcal!!, 1e-9)
        assertNull(entry.nutrition.fiber)
    }

    @Test
    fun identicalManualFoodIsReused() = runTest {
        val mealId = meal()
        val first = repository.getEntry(repository.logFood(draft(mealId)))!!
        val second = repository.getEntry(repository.logFood(draft(mealId, grams = 80.0)))!!
        assertEquals(first.foodId, second.foodId)
    }

    @Test
    fun entryKeepsHistoricalValuesWhenFoodChangesOrIsDeleted() = runTest {
        val id = repository.logFood(draft(meal()))
        val foodId = repository.getEntry(id)!!.foodId!!
        val sql = db.openHelper.writableDatabase
        sql.execSQL("UPDATE foods SET name = 'Changed', energy_kcal_100g = 1 WHERE id = ?", arrayOf<Any>(foodId))
        assertEquals("Oats", repository.getEntry(id)!!.foodName)
        assertEquals(389.0, repository.getEntry(id)!!.per100.energyKcal!!, 0.0)

        sql.execSQL("DELETE FROM foods WHERE id = ?", arrayOf<Any>(foodId))
        val orphan = repository.getEntry(id)!!
        assertNull(orphan.foodId)
        assertEquals(389.0, orphan.per100.energyKcal!!, 0.0)
    }

    @Test
    fun updateAndDeleteEntry() = runTest {
        val mealId = meal()
        val id = repository.logFood(draft(mealId))
        repository.updateEntry(id, draft(mealId, grams = 120.0))
        assertEquals(120.0, repository.getEntry(id)!!.quantity, 0.0)

        repository.deleteEntry(id)
        assertNull(repository.getEntry(id))
    }

    @Test
    fun severalMealsOfTheSameCategoryAreOrderedChronologically() = runTest {
        meal(MealCategory.SNACK, time = LocalTime.of(16, 0), name = "Late snack")
        meal(MealCategory.DINNER, time = LocalTime.of(20, 0))
        meal(MealCategory.SNACK, time = LocalTime.of(10, 0))
        meal(MealCategory.OTHER, date = day.plusDays(1))
        val meals = repository.observeMeals(day, day).first()
        assertEquals(listOf(LocalTime.of(10, 0), LocalTime.of(16, 0), LocalTime.of(20, 0)), meals.map { it.time })
        assertEquals("Late snack", meals[1].customName)
        assertEquals(4, repository.observeMeals(day, day.plusDays(1)).first().size)
    }

    @Test
    fun updateMealRenamesAndReschedulesButKeepsFoods() = runTest {
        val mealId = meal()
        val entryId = repository.logFood(draft(mealId))
        repository.updateMeal(mealId, MealDraft(MealCategory.OTHER, "  Brunch  ", day.plusDays(1), LocalTime.of(11, 0)))
        val updated = repository.getMeal(mealId)!!
        assertEquals(MealCategory.OTHER, updated.category)
        assertEquals("Brunch", updated.customName)
        assertEquals(day.plusDays(1), updated.date)
        assertEquals(mealId, repository.getEntry(entryId)!!.mealId)

        repository.updateMeal(mealId, MealDraft(MealCategory.LUNCH, "   ", day, LocalTime.NOON))
        assertNull(repository.getMeal(mealId)!!.customName)
    }

    @Test
    fun deletingMealDeletesItsFoodsOnly() = runTest {
        val a = meal()
        val b = meal(MealCategory.LUNCH, time = LocalTime.NOON)
        val inA = repository.logFood(draft(a))
        val inB = repository.logFood(draft(b))
        repository.deleteMeal(a)
        assertNull(repository.getMeal(a))
        assertNull(repository.getEntry(inA))
        assertEquals(b, repository.getEntry(inB)!!.mealId)
    }

    @Test
    fun observesEntriesByMealDateInclusiveRange() = runTest {
        repository.logFood(draft(meal(date = day.minusDays(1))))
        repository.logFood(draft(meal(date = day)))
        repository.logFood(draft(meal(date = day.plusDays(1))))
        assertEquals(1, repository.observeEntries(day, day).first().size)
        assertEquals(3, repository.observeEntries(day.minusDays(1), day.plusDays(1)).first().size)
    }
}
