package com.caloriq.app.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import com.caloriq.app.core.database.entity.MealEntity
import kotlinx.coroutines.flow.Flow
import java.time.LocalDate

@Dao
interface MealDao {
    @Insert
    suspend fun insert(meal: MealEntity): Long

    @Update
    suspend fun update(meal: MealEntity)

    @Query("DELETE FROM meals WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT * FROM meals WHERE id = :id")
    suspend fun getById(id: Long): MealEntity?

    /** Meals in an inclusive date range, chronological. */
    @Query("SELECT * FROM meals WHERE date BETWEEN :from AND :to ORDER BY date, time, id")
    fun observeBetween(from: LocalDate, to: LocalDate): Flow<List<MealEntity>>
}
