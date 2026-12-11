package com.caloriq.app.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Update
import com.caloriq.app.core.database.entity.FoodEntryEntity
import kotlinx.coroutines.flow.Flow
import java.time.LocalDate

@Dao
interface FoodEntryDao {
    @Insert
    suspend fun insert(entry: FoodEntryEntity): Long

    @Update
    suspend fun update(entry: FoodEntryEntity)

    @Query("DELETE FROM food_entries WHERE id = :id")
    suspend fun deleteById(id: Long)

    @Query("SELECT * FROM food_entries WHERE id = :id")
    suspend fun getById(id: Long): FoodEntryEntity?

    /** Entries in an inclusive date range, chronological. Used for a day and for exports. */
    @Query("SELECT * FROM food_entries WHERE date BETWEEN :from AND :to ORDER BY date, time, id")
    fun observeBetween(from: LocalDate, to: LocalDate): Flow<List<FoodEntryEntity>>
}
