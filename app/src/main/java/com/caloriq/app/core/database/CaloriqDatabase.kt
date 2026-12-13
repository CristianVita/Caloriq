package com.caloriq.app.core.database

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.TypeConverters
import com.caloriq.app.core.database.dao.FoodDao
import com.caloriq.app.core.database.dao.FoodEntryDao
import com.caloriq.app.core.database.dao.MealDao
import com.caloriq.app.core.database.entity.FoodEntity
import com.caloriq.app.core.database.entity.FoodEntryEntity
import com.caloriq.app.core.database.entity.MealEntity

@Database(
    entities = [FoodEntity::class, MealEntity::class, FoodEntryEntity::class],
    version = 4,
    exportSchema = true,
)
@TypeConverters(Converters::class)
abstract class CaloriqDatabase : RoomDatabase() {
    abstract fun foodDao(): FoodDao
    abstract fun mealDao(): MealDao
    abstract fun foodEntryDao(): FoodEntryDao

    companion object {
        const val NAME = "caloriq.db"

        fun create(context: Context): CaloriqDatabase =
            Room.databaseBuilder(context, CaloriqDatabase::class.java, NAME)
                .addMigrations(MIGRATION_1_2, MIGRATION_2_3, MIGRATION_3_4)
                .build()
    }
}
