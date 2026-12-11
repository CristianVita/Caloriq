package com.caloriq.app.core.database.dao

import androidx.room.Dao
import androidx.room.Query
import com.caloriq.app.core.database.entity.MealEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface MealDao {
    @Query("SELECT * FROM meals ORDER BY sort_order, id")
    fun observeAll(): Flow<List<MealEntity>>
}
