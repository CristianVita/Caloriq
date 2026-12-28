package com.caloriq.app.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import com.caloriq.app.core.database.entity.FoodEntity
import com.caloriq.app.core.model.MeasureUnit

@Dao
interface FoodDao {
    @Insert
    suspend fun insert(food: FoodEntity): Long

    @Update
    suspend fun update(food: FoodEntity)

    @Query("SELECT * FROM foods WHERE id = :id")
    suspend fun getById(id: Long): FoodEntity?

    @Query("SELECT * FROM foods WHERE barcode = :barcode")
    suspend fun getByBarcode(barcode: String): FoodEntity?

    @Query("SELECT * FROM foods WHERE external_id = :externalId LIMIT 1")
    suspend fun getByExternalId(externalId: String): FoodEntity?

    /** All saved foods, most recently used first. The set is small, so it is filtered in memory (diacritics-insensitive). */
    @Query("SELECT * FROM foods ORDER BY COALESCE(last_used_at, updated_at) DESC")
    suspend fun getAll(): List<FoodEntity>

    /** A manually created food with exactly these values (`IS` also matches nulls). */
    @Query(
        """
        SELECT * FROM foods
        WHERE source = 'MANUAL' AND brand IS NULL
          AND name = :name COLLATE NOCASE
          AND energy_kcal_100g IS :energyKcal AND protein_g_100g IS :protein
          AND carbs_g_100g IS :carbs AND fat_g_100g IS :fat AND fiber_g_100g IS :fiber
          AND nutrition_unit IS :unit AND density_g_per_ml IS :density
        LIMIT 1
        """,
    )
    suspend fun findManualFood(
        name: String,
        energyKcal: Double?,
        protein: Double?,
        carbs: Double?,
        fat: Double?,
        fiber: Double?,
        unit: MeasureUnit,
        density: Double?,
    ): FoodEntity?
}
