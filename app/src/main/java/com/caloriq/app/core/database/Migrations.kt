package com.caloriq.app.core.database

import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase

/**
 * v1 -> v2: meals become logged meals with their own date and time.
 * Every (old meal slot, date) pair that has entries becomes one meal, timed at
 * its earliest entry. The four seeded slots map to the default categories;
 * any other slot keeps its name as a custom name under "Other".
 * All food entries are preserved.
 */
internal val MIGRATION_1_2 = object : Migration(1, 2) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL(
            "CREATE TEMP TABLE meal_groups (new_id INTEGER PRIMARY KEY AUTOINCREMENT, " +
                "old_meal_id INTEGER NOT NULL, date TEXT NOT NULL, time TEXT NOT NULL)",
        )
        db.execSQL(
            "INSERT INTO meal_groups (old_meal_id, date, time) " +
                "SELECT meal_id, date, MIN(time) FROM food_entries GROUP BY meal_id, date ORDER BY date, MIN(time), meal_id",
        )
        db.execSQL(
            "CREATE TABLE meals_new (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                "`category` TEXT NOT NULL, `name` TEXT, `date` TEXT NOT NULL, `time` TEXT NOT NULL)",
        )
        db.execSQL(
            "INSERT INTO meals_new (id, category, name, date, time) " +
                "SELECT g.new_id, " +
                "CASE m.sort_order WHEN 0 THEN 'BREAKFAST' WHEN 1 THEN 'LUNCH' WHEN 2 THEN 'DINNER' WHEN 3 THEN 'SNACK' ELSE 'OTHER' END, " +
                "CASE WHEN m.sort_order BETWEEN 0 AND 3 THEN NULL ELSE m.name END, g.date, g.time " +
                "FROM meal_groups g JOIN meals m ON m.id = g.old_meal_id",
        )
        db.execSQL(
            "CREATE TABLE food_entries_new (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `food_id` INTEGER, " +
                "`meal_id` INTEGER NOT NULL, `quantity_g` REAL NOT NULL, `food_name` TEXT NOT NULL, `food_brand` TEXT, " +
                "`energy_kcal_100g` REAL, `protein_g_100g` REAL, `carbs_g_100g` REAL, `fat_g_100g` REAL, `fiber_g_100g` REAL, " +
                "`source` TEXT NOT NULL, `created_at` INTEGER NOT NULL, `updated_at` INTEGER NOT NULL, " +
                "FOREIGN KEY(`food_id`) REFERENCES `foods`(`id`) ON UPDATE NO ACTION ON DELETE SET NULL , " +
                "FOREIGN KEY(`meal_id`) REFERENCES `meals`(`id`) ON UPDATE NO ACTION ON DELETE CASCADE )",
        )
        db.execSQL(
            "INSERT INTO food_entries_new (id, food_id, meal_id, quantity_g, food_name, food_brand, energy_kcal_100g, " +
                "protein_g_100g, carbs_g_100g, fat_g_100g, fiber_g_100g, source, created_at, updated_at) " +
                "SELECT e.id, e.food_id, g.new_id, e.quantity_g, e.food_name, e.food_brand, e.energy_kcal_100g, " +
                "e.protein_g_100g, e.carbs_g_100g, e.fat_g_100g, e.fiber_g_100g, e.source, e.created_at, e.updated_at " +
                "FROM food_entries e JOIN meal_groups g ON g.old_meal_id = e.meal_id AND g.date = e.date",
        )
        db.execSQL("DROP TABLE food_entries")
        db.execSQL("DROP TABLE meals")
        db.execSQL("ALTER TABLE meals_new RENAME TO meals")
        db.execSQL("ALTER TABLE food_entries_new RENAME TO food_entries")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_meals_date_time` ON `meals` (`date`, `time`)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_food_entries_food_id` ON `food_entries` (`food_id`)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_food_entries_meal_id` ON `food_entries` (`meal_id`)")
        db.execSQL("DROP TABLE meal_groups")
    }
}

/**
 * v2 -> v3: Open Food Facts support. Foods and entries gain saturated fat,
 * sugars and salt; foods gain a photo URL, a "corrected" flag and a last-used
 * time. The barcode index becomes unique (no barcodes exist before v3).
 * Existing rows are untouched; new columns start as NULL / 0.
 */
internal val MIGRATION_2_3 = object : Migration(2, 3) {
    override fun migrate(db: SupportSQLiteDatabase) {
        for (table in listOf("foods", "food_entries")) {
            db.execSQL("ALTER TABLE `$table` ADD COLUMN `saturated_fat_g_100g` REAL")
            db.execSQL("ALTER TABLE `$table` ADD COLUMN `sugars_g_100g` REAL")
            db.execSQL("ALTER TABLE `$table` ADD COLUMN `salt_g_100g` REAL")
        }
        db.execSQL("ALTER TABLE `foods` ADD COLUMN `image_url` TEXT")
        db.execSQL("ALTER TABLE `foods` ADD COLUMN `is_corrected` INTEGER NOT NULL DEFAULT 0")
        db.execSQL("ALTER TABLE `foods` ADD COLUMN `last_used_at` INTEGER")
        db.execSQL("DROP INDEX IF EXISTS `index_foods_barcode`")
        db.execSQL("CREATE UNIQUE INDEX IF NOT EXISTS `index_foods_barcode` ON `foods` (`barcode`)")
    }
}

/**
 * v3 -> v4: grams and millilitres. Adds units and optional density.
 * Logged entries were entered and shown in grams per 100 g, and stay that way.
 * Manual foods were typed per 100 g. Imported foods may be liquids, so their
 * reference unit is left unknown and the user is asked on next use.
 */
internal val MIGRATION_3_4 = object : Migration(3, 4) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE `foods` ADD COLUMN `nutrition_unit` TEXT")
        db.execSQL("ALTER TABLE `foods` ADD COLUMN `density_g_per_ml` REAL")
        db.execSQL("UPDATE `foods` SET `nutrition_unit` = 'GRAM' WHERE `source` = 'MANUAL'")
        db.execSQL("ALTER TABLE `food_entries` ADD COLUMN `quantity_unit` TEXT NOT NULL DEFAULT 'GRAM'")
        db.execSQL("ALTER TABLE `food_entries` ADD COLUMN `nutrition_unit` TEXT NOT NULL DEFAULT 'GRAM'")
        db.execSQL("ALTER TABLE `food_entries` ADD COLUMN `density_g_per_ml` REAL")
    }
}
