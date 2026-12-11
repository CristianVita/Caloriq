package com.caloriq.app.core.data.repository

import androidx.room.withTransaction
import com.caloriq.app.core.database.CaloriqDatabase
import com.caloriq.app.core.database.entity.FoodEntity
import com.caloriq.app.core.database.entity.FoodEntryEntity
import com.caloriq.app.core.database.entity.MealEntity
import com.caloriq.app.core.model.FoodEntry
import com.caloriq.app.core.model.FoodEntryDraft
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.Meal
import com.caloriq.app.core.model.NutritionFacts
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import java.time.Clock
import java.time.Instant
import java.time.LocalDate

/** Single entry point for meals, foods and the food log. */
class FoodLogRepository(
    private val database: CaloriqDatabase,
    private val clock: Clock = Clock.systemUTC(),
) {
    private val foodDao = database.foodDao()
    private val mealDao = database.mealDao()
    private val entryDao = database.foodEntryDao()

    fun observeMeals(): Flow<List<Meal>> =
        mealDao.observeAll().map { meals -> meals.map { it.toModel() } }

    /** Entries between [from] and [to], both inclusive. */
    fun observeEntries(from: LocalDate, to: LocalDate): Flow<List<FoodEntry>> =
        entryDao.observeBetween(from, to).map { entries -> entries.map { it.toModel() } }

    suspend fun getEntry(id: Long): FoodEntry? = entryDao.getById(id)?.toModel()

    /** Saves the food (reusing an identical one) and logs the portion. */
    suspend fun logFood(draft: FoodEntryDraft): Long = database.withTransaction {
        val now = clock.instant()
        val foodId = findOrCreateFood(draft, now)
        entryDao.insert(draft.toEntity(foodId = foodId, createdAt = now, updatedAt = now))
    }

    /** Updates only this entry's snapshot; the original food row is never changed. */
    suspend fun updateEntry(id: Long, draft: FoodEntryDraft) = database.withTransaction {
        val existing = entryDao.getById(id) ?: return@withTransaction
        val now = clock.instant()
        val foodId = findOrCreateFood(draft, now)
        entryDao.update(draft.toEntity(foodId, createdAt = existing.createdAt, updatedAt = now).copy(id = id))
    }

    suspend fun deleteEntry(id: Long) = entryDao.deleteById(id)

    private suspend fun findOrCreateFood(draft: FoodEntryDraft, now: Instant): Long {
        val facts = draft.per100g
        val name = draft.foodName.trim()
        return foodDao.findManualFood(name, facts.energyKcal, facts.protein, facts.carbs, facts.fat, facts.fiber)?.id
            ?: foodDao.insert(
                FoodEntity(
                    name = name,
                    energyKcalPer100g = facts.energyKcal,
                    proteinPer100g = facts.protein,
                    carbsPer100g = facts.carbs,
                    fatPer100g = facts.fat,
                    fiberPer100g = facts.fiber,
                    source = FoodSource.MANUAL,
                    createdAt = now,
                    updatedAt = now,
                ),
            )
    }
}

private fun MealEntity.toModel() = Meal(id = id, name = name, sortOrder = sortOrder)

private fun FoodEntryEntity.toModel() = FoodEntry(
    id = id,
    foodId = foodId,
    mealId = mealId,
    date = date,
    time = time,
    foodName = foodName,
    quantityGrams = quantityGrams,
    per100g = NutritionFacts(
        energyKcal = energyKcalPer100g,
        protein = proteinPer100g,
        carbs = carbsPer100g,
        fat = fatPer100g,
        fiber = fiberPer100g,
    ),
    source = source,
)

private fun FoodEntryDraft.toEntity(foodId: Long?, createdAt: Instant, updatedAt: Instant) = FoodEntryEntity(
    foodId = foodId,
    mealId = mealId,
    date = date,
    time = time,
    quantityGrams = quantityGrams,
    foodName = foodName.trim(),
    energyKcalPer100g = per100g.energyKcal,
    proteinPer100g = per100g.protein,
    carbsPer100g = per100g.carbs,
    fatPer100g = per100g.fat,
    fiberPer100g = per100g.fiber,
    source = FoodSource.MANUAL,
    createdAt = createdAt,
    updatedAt = updatedAt,
)
