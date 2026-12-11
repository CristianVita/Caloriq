package com.caloriq.app.core.database.entity

import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey
import com.caloriq.app.core.model.MealCategory
import java.time.LocalDate
import java.time.LocalTime

/** A meal logged on [date] at [time]; [name] is an optional custom name. */
@Entity(tableName = "meals", indices = [Index(value = ["date", "time"])])
data class MealEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val category: MealCategory,
    val name: String?,
    val date: LocalDate,
    val time: LocalTime,
)
