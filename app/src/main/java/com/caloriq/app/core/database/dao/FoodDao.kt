package com.caloriq.app.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import com.caloriq.app.core.database.entity.FoodEntity

@Dao
interface FoodDao {
    @Insert
    suspend fun insert(food: FoodEntity): Long

    /** A manually created food with exactly these values (`IS` also matches nulls). */
    @Query(
        """
        SELECT * FROM foods
        WHERE source = 'MANUAL' AND brand IS NULL
          AND name = :name COLLATE NOCASE
          AND energy_kcal_100g IS :energyKcal AND protein_g_100g IS :protein
          AND carbs_g_100g IS :carbs AND fat_g_100g IS :fat AND fiber_g_100g IS :fiber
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
    ): FoodEntity?
}
