package com.caloriq.app.core.database

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.TypeConverters
import androidx.sqlite.db.SupportSQLiteDatabase
import com.caloriq.app.R
import com.caloriq.app.core.database.dao.FoodDao
import com.caloriq.app.core.database.dao.FoodEntryDao
import com.caloriq.app.core.database.dao.MealDao
import com.caloriq.app.core.database.entity.FoodEntity
import com.caloriq.app.core.database.entity.FoodEntryEntity
import com.caloriq.app.core.database.entity.MealEntity

@Database(
    entities = [FoodEntity::class, MealEntity::class, FoodEntryEntity::class],
    version = 1,
    exportSchema = true,
)
@TypeConverters(Converters::class)
abstract class CaloriqDatabase : RoomDatabase() {
    abstract fun foodDao(): FoodDao
    abstract fun mealDao(): MealDao
    abstract fun foodEntryDao(): FoodEntryDao

    companion object {
        private const val NAME = "caloriq.db"

        fun create(context: Context): CaloriqDatabase =
            Room.databaseBuilder(context, CaloriqDatabase::class.java, NAME)
                .addCallback(defaultMealsCallback(context))
                .build()

        /** Seeds the default meal slots when the database file is first created. */
        fun defaultMealsCallback(context: Context): Callback {
            val names = listOf(
                R.string.meal_breakfast,
                R.string.meal_lunch,
                R.string.meal_dinner,
                R.string.meal_snack,
            ).map(context::getString)
            return object : Callback() {
                override fun onCreate(db: SupportSQLiteDatabase) {
                    names.forEachIndexed { index, name ->
                        db.execSQL("INSERT INTO meals (name, sort_order) VALUES (?, ?)", arrayOf<Any>(name, index))
                    }
                }
            }
        }
    }
}
