package com.caloriq.app.core.data

import android.content.Context
import androidx.room.Room
import androidx.sqlite.db.SupportSQLiteDatabase
import androidx.sqlite.db.SupportSQLiteOpenHelper
import androidx.sqlite.db.framework.FrameworkSQLiteOpenHelperFactory
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.database.CaloriqDatabase
import com.caloriq.app.core.database.MIGRATION_1_2
import com.caloriq.app.core.database.MIGRATION_2_3
import com.caloriq.app.core.database.MIGRATION_3_4
import com.caloriq.app.core.model.MealCategory
import com.caloriq.app.core.model.MeasureUnit
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import java.time.LocalDate
import java.time.LocalTime

/** Builds a real v1 database file, then opens it with Room so MIGRATION_1_2 runs. */
@RunWith(AndroidJUnit4::class)
class MigrationTest {

    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val dbName = "migration-test.db"

    @Test
    fun migratesV1EntriesIntoDatedMealsWithoutLosingData() = runTest {
        context.deleteDatabase(dbName)
        createV1Database()

        val db = Room.databaseBuilder(context, CaloriqDatabase::class.java, dbName)
            .addMigrations(MIGRATION_1_2, MIGRATION_2_3, MIGRATION_3_4)
            .build()
        try {
            val repository = FoodLogRepository(db)
            val d1 = LocalDate.of(2026, 12, 10)
            val d2 = LocalDate.of(2026, 12, 11)
            val meals = repository.observeMeals(d1, d2).first()
            // (Breakfast, d1), (Breakfast, d2), (Snack, d2), (Custom slot, d2): one meal per slot per day.
            assertEquals(4, meals.size)
            assertEquals(listOf(d1, d2, d2, d2), meals.map { it.date })
            assertEquals(MealCategory.BREAKFAST, meals[0].category)
            // Meal time is the earliest entry time of its group.
            assertEquals(LocalTime.of(7, 45), meals[1].time)
            assertEquals(MealCategory.SNACK, meals[2].category)
            assertNull(meals[2].customName)
            assertEquals(MealCategory.OTHER, meals[3].category)
            assertEquals("Pre-run", meals[3].customName)

            val entries = repository.observeEntries(d1, d2).first()
            assertEquals(5, entries.size)
            assertEquals(setOf("Oats", "Eggs", "Apple", "Banana", "Gel"), entries.map { it.foodName }.toSet())
            val eggs = entries.first { it.foodName == "Eggs" }
            assertEquals(meals[1].id, eggs.mealId)
            assertEquals(150.0, eggs.quantity, 0.0)
            assertEquals(143.0, eggs.per100.energyKcal!!, 0.0)
            assertNull(eggs.per100.fiber)
            // Foods table untouched and still linked.
            assertEquals(1L, entries.first { it.foodName == "Oats" }.foodId)
        } finally {
            db.close()
            context.deleteDatabase(dbName)
        }
    }

    @Test
    fun migrationTo3KeepsFoodsAndEntriesAndEnforcesUniqueBarcodes() = runTest {
        context.deleteDatabase(dbName)
        createV1Database()

        val db = Room.databaseBuilder(context, CaloriqDatabase::class.java, dbName)
            .addMigrations(MIGRATION_1_2, MIGRATION_2_3, MIGRATION_3_4)
            .build()
        try {
            val oats = db.foodDao().getById(1)!!
            assertEquals("Oats", oats.name)
            assertEquals(389.0, oats.energyKcalPer100g!!, 0.0)
            assertNull(oats.saltPer100g)
            assertNull(oats.imageUrl)
            assertEquals(false, oats.isCorrected)
            assertEquals(5, FoodLogRepository(db).observeEntries(LocalDate.of(2026, 12, 10), LocalDate.of(2026, 12, 11)).first().size)

            val food = oats.copy(id = 0, name = "Milk", barcode = "5941355000688")
            db.foodDao().insert(food)
            try {
                db.foodDao().insert(food.copy(name = "Milk again"))
                fail("a barcode must be unique")
            } catch (_: android.database.sqlite.SQLiteConstraintException) {
                // expected
            }
            // Foods without a barcode are not affected by the unique index.
            db.foodDao().insert(oats.copy(id = 0, name = "Another manual food"))
        } finally {
            db.close()
            context.deleteDatabase(dbName)
        }
    }

    @Test
    fun migrationTo4KeepsHistoryInGramsAndLeavesImportedUnitsUnknown() = runTest {
        context.deleteDatabase(dbName)
        createV3Database()

        val db = Room.databaseBuilder(context, CaloriqDatabase::class.java, dbName)
            .addMigrations(MIGRATION_1_2, MIGRATION_2_3, MIGRATION_3_4)
            .build()
        try {
            assertEquals(MeasureUnit.GRAM, db.foodDao().getById(1)!!.nutritionUnit) // manual
            val imported = db.foodDao().getById(2)!!
            assertNull(imported.nutritionUnit)
            assertEquals(64.0, imported.energyKcalPer100g!!, 0.0)

            val entries = FoodLogRepository(db)
                .observeEntries(LocalDate.of(2026, 12, 10), LocalDate.of(2026, 12, 11)).first()
            assertEquals(5, entries.size)
            entries.forEach {
                assertEquals(MeasureUnit.GRAM, it.quantityUnit)
                assertEquals(MeasureUnit.GRAM, it.nutritionUnit)
                assertNull(it.densityGPerMl)
            }
            assertEquals(214.5, entries.first { it.foodName == "Eggs" }.nutrition.energyKcal!!, 1e-9)
        } finally {
            db.close()
            context.deleteDatabase(dbName)
        }
    }

    /** A version 3 file (the released schema), built with the earlier migrations, holding an imported food. */
    private fun createV3Database() {
        createV1Database()
        val helper = FrameworkSQLiteOpenHelperFactory().create(
            SupportSQLiteOpenHelper.Configuration.builder(context)
                .name(dbName)
                .callback(object : SupportSQLiteOpenHelper.Callback(3) {
                    override fun onCreate(db: SupportSQLiteDatabase) = Unit
                    override fun onUpgrade(db: SupportSQLiteDatabase, oldVersion: Int, newVersion: Int) {
                        MIGRATION_1_2.migrate(db)
                        MIGRATION_2_3.migrate(db)
                        db.execSQL(
                            "INSERT INTO foods (id, name, energy_kcal_100g, source, barcode, created_at, updated_at) " +
                                "VALUES (2, 'Lapte', 64, 'OPEN_FOOD_FACTS', '5941355000688', 0, 0)",
                        )
                    }
                })
                .build(),
        )
        helper.writableDatabase.close()
        helper.close()
    }

    private fun createV1Database() {
        val helper = FrameworkSQLiteOpenHelperFactory().create(
            SupportSQLiteOpenHelper.Configuration.builder(context)
                .name(dbName)
                .callback(object : SupportSQLiteOpenHelper.Callback(1) {
                    override fun onCreate(db: SupportSQLiteDatabase) = seedV1(db)
                    override fun onUpgrade(db: SupportSQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit
                })
                .build(),
        )
        helper.writableDatabase.close()
        helper.close()
    }

    private fun seedV1(db: SupportSQLiteDatabase) {
        db.execSQL("CREATE TABLE `foods` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `name` TEXT NOT NULL, `brand` TEXT, `energy_kcal_100g` REAL, `protein_g_100g` REAL, `carbs_g_100g` REAL, `fat_g_100g` REAL, `fiber_g_100g` REAL, `source` TEXT NOT NULL, `external_id` TEXT, `barcode` TEXT, `created_at` INTEGER NOT NULL, `updated_at` INTEGER NOT NULL)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_foods_name` ON `foods` (`name`)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_foods_barcode` ON `foods` (`barcode`)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_foods_source_external_id` ON `foods` (`source`, `external_id`)")
        db.execSQL("CREATE TABLE `meals` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `name` TEXT NOT NULL, `sort_order` INTEGER NOT NULL)")
        db.execSQL("CREATE TABLE `food_entries` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `food_id` INTEGER, `meal_id` INTEGER NOT NULL, `date` TEXT NOT NULL, `time` TEXT NOT NULL, `quantity_g` REAL NOT NULL, `food_name` TEXT NOT NULL, `food_brand` TEXT, `energy_kcal_100g` REAL, `protein_g_100g` REAL, `carbs_g_100g` REAL, `fat_g_100g` REAL, `fiber_g_100g` REAL, `source` TEXT NOT NULL, `created_at` INTEGER NOT NULL, `updated_at` INTEGER NOT NULL, FOREIGN KEY(`food_id`) REFERENCES `foods`(`id`) ON UPDATE NO ACTION ON DELETE SET NULL , FOREIGN KEY(`meal_id`) REFERENCES `meals`(`id`) ON UPDATE NO ACTION ON DELETE RESTRICT )")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_food_entries_date_time` ON `food_entries` (`date`, `time`)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_food_entries_food_id` ON `food_entries` (`food_id`)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_food_entries_meal_id` ON `food_entries` (`meal_id`)")
        db.execSQL("CREATE TABLE IF NOT EXISTS room_master_table (id INTEGER PRIMARY KEY,identity_hash TEXT)")
        db.execSQL("INSERT INTO foods (id, name, energy_kcal_100g, protein_g_100g, carbs_g_100g, fat_g_100g, source, created_at, updated_at) VALUES (1, 'Oats', 389, 16.9, 66.3, 6.9, 'MANUAL', 0, 0)")
        // Seeded slots (localised names) plus one extra slot.
        db.execSQL("INSERT INTO meals (id, name, sort_order) VALUES (1, 'Mic dejun', 0), (2, 'Pranz', 1), (3, 'Cina', 2), (4, 'Gustare', 3), (5, 'Pre-run', 4)")
        fun entry(foodId: String, mealId: Int, date: String, time: String, name: String, grams: Double, kcal: Double) =
            db.execSQL(
                "INSERT INTO food_entries (food_id, meal_id, date, time, quantity_g, food_name, energy_kcal_100g, protein_g_100g, carbs_g_100g, fat_g_100g, fiber_g_100g, source, created_at, updated_at) " +
                    "VALUES ($foodId, $mealId, '$date', '$time', $grams, '$name', $kcal, 1, 1, 1, NULL, 'MANUAL', 0, 0)",
            )
        entry("1", 1, "2026-12-10", "08:00", "Oats", 40.0, 389.0)
        entry("NULL", 1, "2026-12-11", "08:10", "Eggs", 150.0, 143.0)
        entry("NULL", 1, "2026-12-11", "07:45", "Apple", 100.0, 52.0)
        entry("NULL", 4, "2026-12-11", "15:00", "Banana", 120.0, 89.0)
        entry("NULL", 5, "2026-12-11", "17:30", "Gel", 40.0, 300.0)
    }
}
