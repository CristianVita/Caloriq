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

    /** Entries of meals in an inclusive date range, chronological. Used for a day and for exports. */
    @Query(
        "SELECT e.* FROM food_entries e JOIN meals m ON m.id = e.meal_id " +
            "WHERE m.date BETWEEN :from AND :to ORDER BY m.date, m.time, m.id, e.id",
    )
    fun observeBetween(from: LocalDate, to: LocalDate): Flow<List<FoodEntryEntity>>
}
