import 'dart:async';

import 'package:sqflite/sqflite.dart';

/// The local database. The food diary tables are the Kotlin app's Room schema
/// version 4 (same tables, columns, indices and foreign keys), so its data moves
/// over row by row. Version 5 adds the weight diary, version 6 the saved meals, version 7
/// water and recipes, version 8 activities, version 9 planned activities,
/// version 10 repeating plans.
class CaloriqDatabase {
  CaloriqDatabase._(this.db);

  static const fileName = 'caloriq.db';
  static const version = 10;

  /// The schema of the Kotlin app; its databases and older backups can be imported.
  static const kotlinVersion = 4;

  static Future<CaloriqDatabase> open(String path, {DatabaseFactory? factory}) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        singleInstance: path != inMemoryDatabasePath,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final statement in _schema) {
            await db.execute(statement);
          }
          await db.execute(_weightTable);
          await db.execute(_savedMealTable);
          await db.execute(_waterTable);
          await db.execute(_recipeTable);
          await db.execute(_activityTable);
          await db.execute(_planTable);
        },
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 5) await db.execute(_weightTable);
          if (oldVersion < 6) await db.execute(_savedMealTable);
          if (oldVersion < 7) {
            await db.execute(_waterTable);
            await db.execute(_recipeTable);
          }
          if (oldVersion < 8) await db.execute(_activityTable);
          // The table created above already has the newer columns.
          if (oldVersion == 8) {
            await db.execute('ALTER TABLE activity_entries ADD COLUMN done INTEGER NOT NULL DEFAULT 1');
          }
          if (oldVersion == 8 || oldVersion == 9) {
            await db.execute('ALTER TABLE activity_entries ADD COLUMN plan INTEGER');
            await db.execute('ALTER TABLE activity_entries ADD COLUMN ask_at TEXT');
          }
          if (oldVersion < 10) await db.execute(_planTable);
        },
      ),
    );
    return CaloriqDatabase._(db);
  }

  /// For reads; write through [write] so that watchers are told.
  final Database db;
  final _changes = StreamController<void>.broadcast();

  /// Runs [action] in one transaction and then refreshes every [watch].
  Future<T> write<T>(Future<T> Function(Transaction txn) action) async {
    final result = await db.transaction(action);
    _changes.add(null);
    return result;
  }

  /// The result of [query] now and again after every write.
  Stream<T> watch<T>(Future<T> Function() query) => Stream<T>.multi((controller) {
    Future<void> emit() async {
      try {
        controller.add(await query());
      } catch (error, stack) {
        controller.addError(error, stack);
      }
    }

    final subscription = _changes.stream.listen((_) => emit());
    controller.onCancel = subscription.cancel;
    emit();
  });

  Future<void> close() async {
    await _changes.close();
    await db.close();
  }

  static const _weightTable = 'CREATE TABLE weight_entries (date TEXT PRIMARY KEY NOT NULL, weight_kg REAL NOT NULL)';

  /// [items] is the JSON list of the portions' `food_entries` columns.
  static const _savedMealTable =
      'CREATE TABLE saved_meals (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, name TEXT NOT NULL, items TEXT NOT NULL)';

  static const _waterTable = 'CREATE TABLE water_entries (date TEXT PRIMARY KEY NOT NULL, ml INTEGER NOT NULL)';

  /// [items] is the JSON list of the ingredients.
  static const _recipeTable =
      'CREATE TABLE recipes (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, name TEXT NOT NULL, '
      'portions INTEGER NOT NULL, items TEXT NOT NULL)';

  /// [activity] is null for one the user named.
  static const _activityTable =
      'CREATE TABLE activity_entries (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, date TEXT NOT NULL, activity TEXT, '
      'name TEXT NOT NULL, level TEXT NOT NULL, minutes INTEGER NOT NULL, kcal REAL NOT NULL, done INTEGER NOT NULL DEFAULT 1, '
      'plan INTEGER, ask_at TEXT)';

  /// [weekdays] is a bit per day, Monday first. [generated] is the last day already added to the diary.
  static const _planTable =
      'CREATE TABLE activity_plans (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, activity TEXT, name TEXT NOT NULL, '
      'weekdays INTEGER NOT NULL, every INTEGER NOT NULL, start TEXT NOT NULL, generated TEXT NOT NULL, '
      'ask_at TEXT NOT NULL)';

  static const _schema = [
    'CREATE TABLE foods (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, name TEXT NOT NULL, brand TEXT, '
        'energy_kcal_100g REAL, protein_g_100g REAL, carbs_g_100g REAL, fat_g_100g REAL, fiber_g_100g REAL, '
        'saturated_fat_g_100g REAL, sugars_g_100g REAL, salt_g_100g REAL, nutrition_unit TEXT, density_g_per_ml REAL, '
        'source TEXT NOT NULL, external_id TEXT, barcode TEXT, image_url TEXT, is_corrected INTEGER NOT NULL DEFAULT 0, '
        'last_used_at INTEGER, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
    'CREATE INDEX index_foods_name ON foods (name)',
    'CREATE UNIQUE INDEX index_foods_barcode ON foods (barcode)',
    'CREATE INDEX index_foods_source_external_id ON foods (source, external_id)',
    'CREATE TABLE meals (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, category TEXT NOT NULL, name TEXT, '
        'date TEXT NOT NULL, time TEXT NOT NULL)',
    'CREATE INDEX index_meals_date_time ON meals (date, time)',
    'CREATE TABLE food_entries (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, food_id INTEGER, '
        'meal_id INTEGER NOT NULL, quantity_g REAL NOT NULL, quantity_unit TEXT NOT NULL DEFAULT \'GRAM\', '
        'nutrition_unit TEXT NOT NULL DEFAULT \'GRAM\', density_g_per_ml REAL, food_name TEXT NOT NULL, food_brand TEXT, '
        'energy_kcal_100g REAL, protein_g_100g REAL, carbs_g_100g REAL, fat_g_100g REAL, fiber_g_100g REAL, '
        'saturated_fat_g_100g REAL, sugars_g_100g REAL, salt_g_100g REAL, source TEXT NOT NULL, '
        'created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, '
        'FOREIGN KEY(food_id) REFERENCES foods(id) ON UPDATE NO ACTION ON DELETE SET NULL, '
        'FOREIGN KEY(meal_id) REFERENCES meals(id) ON UPDATE NO ACTION ON DELETE CASCADE)',
    'CREATE INDEX index_food_entries_food_id ON food_entries (food_id)',
    'CREATE INDEX index_food_entries_meal_id ON food_entries (meal_id)',
  ];
}
