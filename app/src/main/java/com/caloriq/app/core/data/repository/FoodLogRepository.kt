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
import com.caloriq.app.core.model.MealDraft
import com.caloriq.app.core.model.MealTarget
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.PendingMeal
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import java.time.Clock
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.temporal.ChronoUnit

/** Single entry point for meals, foods and the food log. */
class FoodLogRepository(
    private val database: CaloriqDatabase,
    private val clock: Clock = Clock.systemUTC(),
) {
    private val foodDao = database.foodDao()
    private val mealDao = database.mealDao()
    private val entryDao = database.foodEntryDao()

    /** Meals between [from] and [to], both inclusive, in chronological order. */
    fun observeMeals(from: LocalDate, to: LocalDate): Flow<List<Meal>> =
        mealDao.observeBetween(from, to).map { meals -> meals.map { it.toModel() } }

    suspend fun getMeal(id: Long): Meal? = mealDao.getById(id)?.toModel()

    suspend fun createMeal(draft: MealDraft): Long = mealDao.insert(draft.toEntity())

    /** Renames, recategorises or reschedules a meal; its foods are kept. */
    suspend fun updateMeal(id: Long, draft: MealDraft) = mealDao.update(draft.toEntity().copy(id = id))

    /** Deletes the meal together with all its foods. */
    suspend fun deleteMeal(id: Long) = mealDao.deleteById(id)

    /** Entries between [from] and [to], both inclusive. */
    fun observeEntries(from: LocalDate, to: LocalDate): Flow<List<FoodEntry>> =
        entryDao.observeBetween(from, to).map { entries -> entries.map { it.toModel() } }

    suspend fun getEntry(id: Long): FoodEntry? = entryDao.getById(id)?.toModel()

    /** Saves the food (reusing an identical one) and logs the portion. */
    suspend fun logFood(draft: FoodEntryDraft): Long = database.withTransaction {
        val now = clock.instant()
        val foodId = findOrCreateFood(draft, now)
        val mealId = resolveMealId(draft.mealId)
        entryDao.insert(draft.copy(mealId = mealId).toEntity(foodId = foodId, createdAt = now, updatedAt = now))
    }

    /** A [PendingMeal] id becomes the latest meal of that category and date, created if missing. */
    private suspend fun resolveMealId(mealId: Long): Long {
        val pending = PendingMeal.fromMealId(mealId) ?: return mealId
        val existing = observeMeals(pending.date, pending.date).first().lastOrNull { it.category == pending.category }
        return existing?.id
            ?: createMeal(MealDraft(pending.category, null, pending.date, LocalTime.now().truncatedTo(ChronoUnit.MINUTES)))
    }

    /** Updates only this entry's snapshot; the original food row is never changed. */
    suspend fun updateEntry(id: Long, draft: FoodEntryDraft) = database.withTransaction {
        val existing = entryDao.getById(id) ?: return@withTransaction
        val now = clock.instant()
        val foodId = findOrCreateFood(draft, now)
        entryDao.update(draft.toEntity(foodId, createdAt = existing.createdAt, updatedAt = now).copy(id = id))
    }

    suspend fun deleteEntry(id: Long) = entryDao.deleteById(id)

    /** Moves the entry, with its nutrition snapshot, to [target]. */
    suspend fun moveEntry(id: Long, target: MealTarget) = database.withTransaction {
        val entry = entryDao.getById(id) ?: return@withTransaction
        entryDao.update(entry.copy(mealId = mealIdOf(target), updatedAt = clock.instant()))
    }

    /** Adds a copy of the entry to [target]; the original stays where it is. */
    suspend fun copyEntry(id: Long, target: MealTarget) = database.withTransaction {
        val entry = entryDao.getById(id) ?: return@withTransaction
        val now = clock.instant()
        entryDao.insert(entry.copy(id = 0, mealId = mealIdOf(target), createdAt = now, updatedAt = now))
    }

    private suspend fun mealIdOf(target: MealTarget): Long = when (target) {
        is MealTarget.Existing -> target.mealId
        is MealTarget.New -> createMeal(target.draft)
    }

    /**
     * The saved food for a draft: the given [FoodEntryDraft.foodId] (saved
     * beforehand by [FoodCatalogRepository.saveFood]), otherwise an identical
     * manual food or a new one. Imported foods are never recreated as manual.
     */
    private suspend fun findOrCreateFood(draft: FoodEntryDraft, now: Instant): Long? {
        if (draft.foodId != null) return draft.foodId
        if (draft.source != FoodSource.MANUAL) return null
        val facts = draft.per100
        val name = draft.foodName.trim()
        return foodDao.findManualFood(
            name, facts.energyKcal, facts.protein, facts.carbs, facts.fat, facts.fiber, draft.nutritionUnit, draft.densityGPerMl,
        )?.id
            ?: foodDao.insert(
                FoodEntity(
                    name = name,
                    energyKcalPer100g = facts.energyKcal,
                    proteinPer100g = facts.protein,
                    carbsPer100g = facts.carbs,
                    fatPer100g = facts.fat,
                    fiberPer100g = facts.fiber,
                    saturatedFatPer100g = facts.saturatedFat,
                    sugarsPer100g = facts.sugars,
                    saltPer100g = facts.salt,
                    nutritionUnit = draft.nutritionUnit,
                    densityGPerMl = draft.densityGPerMl,
                    source = FoodSource.MANUAL,
                    lastUsedAt = now,
                    createdAt = now,
                    updatedAt = now,
                ),
            )
    }
}

private fun MealEntity.toModel() = Meal(id = id, category = category, customName = name, date = date, time = time)

private fun MealDraft.toEntity() = MealEntity(
    category = category,
    name = customName?.trim()?.takeIf { it.isNotEmpty() },
    date = date,
    time = time,
)

private fun FoodEntryEntity.toModel() = FoodEntry(
    id = id,
    foodId = foodId,
    mealId = mealId,
    foodName = foodName,
    quantity = quantity,
    quantityUnit = quantityUnit,
    nutritionUnit = nutritionUnit,
    densityGPerMl = densityGPerMl,
    per100 = NutritionFacts(
        energyKcal = energyKcalPer100g,
        protein = proteinPer100g,
        carbs = carbsPer100g,
        fat = fatPer100g,
        fiber = fiberPer100g,
        saturatedFat = saturatedFatPer100g,
        sugars = sugarsPer100g,
        salt = saltPer100g,
    ),
    source = source,
    foodBrand = foodBrand,
)

private fun FoodEntryDraft.toEntity(foodId: Long?, createdAt: Instant, updatedAt: Instant) = FoodEntryEntity(
    foodId = foodId,
    mealId = mealId,
    quantity = quantity,
    quantityUnit = quantityUnit,
    nutritionUnit = nutritionUnit,
    densityGPerMl = densityGPerMl,
    foodName = foodName.trim(),
    foodBrand = brand,
    energyKcalPer100g = per100.energyKcal,
    proteinPer100g = per100.protein,
    carbsPer100g = per100.carbs,
    fatPer100g = per100.fat,
    fiberPer100g = per100.fiber,
    saturatedFatPer100g = per100.saturatedFat,
    sugarsPer100g = per100.sugars,
    saltPer100g = per100.salt,
    source = source,
    createdAt = createdAt,
    updatedAt = updatedAt,
)
