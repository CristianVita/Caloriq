import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/dates.dart';
import '../domain/food.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import '../domain/saved_meal.dart';
import 'database.dart';
import 'rows.dart';

/// Single entry point for meals and the food log.
class FoodLogRepository {
  FoodLogRepository(this._database, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final CaloriqDatabase _database;
  final DateTime Function() _now;

  /// Meals between [from] and [to], both inclusive, in chronological order.
  Future<List<Meal>> meals(LocalDate from, LocalDate to) => _meals(_database.db, from, to);

  Stream<List<Meal>> watchMeals(LocalDate from, LocalDate to) => _database.watch(() => meals(from, to));

  Future<Meal?> getMeal(int id) async {
    final rows = await _database.db.query('meals', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : mealOf(rows.first);
  }

  Future<int> createMeal(MealDraft draft) => _database.write((txn) => txn.insert('meals', mealColumns(draft)));

  /// Renames, recategorises or reschedules a meal; its foods are kept.
  Future<void> updateMeal(int id, MealDraft draft) =>
      _database.write((txn) => txn.update('meals', mealColumns(draft), where: 'id = ?', whereArgs: [id]));

  /// Deletes the meal together with all its foods.
  Future<void> deleteMeal(int id) => _database.write((txn) => txn.delete('meals', where: 'id = ?', whereArgs: [id]));

  /// Entries of the meals between [from] and [to], both inclusive, chronological.
  Future<List<FoodEntry>> entries(LocalDate from, LocalDate to) async {
    final rows = await _database.db.rawQuery(
      'SELECT e.* FROM food_entries e JOIN meals m ON m.id = e.meal_id '
      'WHERE m.date BETWEEN ? AND ? ORDER BY m.date, m.time, m.id, e.id',
      [from.toString(), to.toString()],
    );
    return rows.map(entryOf).toList();
  }

  Stream<List<FoodEntry>> watchEntries(LocalDate from, LocalDate to) => _database.watch(() => entries(from, to));

  Future<FoodEntry?> getEntry(int id) async {
    final row = await _entryRow(_database.db, id);
    return row == null ? null : entryOf(row);
  }

  /// Saves the food (reusing an identical one) and logs the portion.
  Future<int> logFood(FoodEntryDraft draft) => _database.write((txn) async {
    final now = _now().millisecondsSinceEpoch;
    final foodId = await _findOrCreateFood(txn, draft, now);
    final mealId = await _resolveMealId(txn, draft.mealId);
    return txn.insert('food_entries', {
      ..._entryColumns(draft, foodId),
      'meal_id': mealId,
      'created_at': now,
      'updated_at': now,
    });
  });

  /// Updates only this entry's snapshot; the original food row is never changed.
  Future<void> updateEntry(int id, FoodEntryDraft draft) => _database.write((txn) async {
    if (await _entryRow(txn, id) == null) return;
    final now = _now().millisecondsSinceEpoch;
    final foodId = await _findOrCreateFood(txn, draft, now);
    await txn.update(
      'food_entries',
      {..._entryColumns(draft, foodId), 'meal_id': draft.mealId, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
  });

  /// The amount logged the last time food [foodId] was eaten.
  Future<({double quantity, MeasureUnit unit})?> lastPortion(int foodId) async {
    final rows = await _database.db.query(
      'food_entries',
      columns: ['quantity_g', 'quantity_unit'],
      where: 'food_id = ?',
      whereArgs: [foodId],
      orderBy: 'created_at DESC, id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (
      quantity: (rows.first['quantity_g'] as num).toDouble(),
      unit: MeasureUnit.fromDb(rows.first['quantity_unit'] as String),
    );
  }

  /// The latest earlier meal, of the same category as [mealId], that has foods.
  Future<({Meal meal, List<FoodEntry> entries})?> previousMeal(int mealId) async {
    final pending = PendingMeal.fromMealId(mealId);
    final current = pending == null ? await getMeal(mealId) : null;
    final category = pending?.category ?? current?.category;
    final date = pending?.date ?? current?.date;
    // Snacks and other meals have no usual content to repeat.
    if (category == null || category == MealCategory.snack || category == MealCategory.other) return null;
    final rows = await _database.db.rawQuery(
      'SELECT * FROM meals m WHERE category = ? AND date < ? '
      'AND EXISTS (SELECT 1 FROM food_entries e WHERE e.meal_id = m.id) ORDER BY date DESC, time DESC, id DESC LIMIT 1',
      [category.dbName, date.toString()],
    );
    if (rows.isEmpty) return null;
    final meal = mealOf(rows.first);
    return (meal: meal, entries: await _entriesOf(meal.id));
  }

  /// Logs copies of [entries], with their nutrition snapshots, to meal [mealId].
  Future<void> addPortions(List<FoodEntry> entries, int mealId) => _database.write((txn) async {
    final now = _now().millisecondsSinceEpoch;
    final target = await _resolveMealId(txn, mealId);
    for (final entry in entries) {
      // The food may be gone, for example after another database was restored.
      final known = entry.foodId == null
          ? 0
          : await txn.update('foods', {'last_used_at': now}, where: 'id = ?', whereArgs: [entry.foodId]);
      await txn.insert('food_entries', {
        ..._portionColumns(entry),
        'food_id': known == 0 ? null : entry.foodId,
        'meal_id': target,
        'created_at': now,
        'updated_at': now,
      });
    }
  });

  /// Keeps the foods of meal [mealId] under [name].
  Future<void> saveMeal(int mealId, String name) => _database.write((txn) async {
    final rows = await txn.query('food_entries', where: 'meal_id = ?', whereArgs: [mealId], orderBy: 'id');
    if (rows.isEmpty) return;
    final items = [for (final row in rows) _portionColumns(entryOf(row))];
    await txn.insert('saved_meals', {'name': name.trim(), 'items': jsonEncode(items)});
  });

  Future<List<SavedMeal>> savedMeals() async => [
    for (final row in await _database.db.query('saved_meals', orderBy: 'name COLLATE NOCASE, id'))
      SavedMeal(
        id: row['id'] as int,
        name: row['name'] as String,
        entries: [
          for (final item in jsonDecode(row['items'] as String) as List)
            entryOf({...item as Map<String, Object?>, 'id': 0, 'meal_id': 0}),
        ],
      ),
  ];

  Stream<List<SavedMeal>> watchSavedMeals() => _database.watch(savedMeals);

  Future<void> deleteSavedMeal(int id) =>
      _database.write((txn) => txn.delete('saved_meals', where: 'id = ?', whereArgs: [id]));

  Future<List<FoodEntry>> _entriesOf(int mealId) async {
    final rows = await _database.db.query('food_entries', where: 'meal_id = ?', whereArgs: [mealId], orderBy: 'id');
    return rows.map(entryOf).toList();
  }

  Row _portionColumns(FoodEntry e) => {
    ...factsColumns(e.per100),
    'food_id': e.foodId,
    'quantity_g': e.quantity,
    'quantity_unit': e.quantityUnit.dbName,
    'nutrition_unit': e.nutritionUnit.dbName,
    'density_g_per_ml': e.densityGPerMl,
    'food_name': e.foodName,
    'food_brand': e.foodBrand,
    'source': e.source.dbName,
  };

  Future<void> deleteEntry(int id) =>
      _database.write((txn) => txn.delete('food_entries', where: 'id = ?', whereArgs: [id]));

  /// Moves the entry, with its nutrition snapshot, to [target].
  Future<void> moveEntry(int id, MealTarget target) => _database.write((txn) async {
    if (await _entryRow(txn, id) == null) return;
    await txn.update(
      'food_entries',
      {'meal_id': await _mealIdOf(txn, target), 'updated_at': _now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  });

  /// Adds a copy of the entry to [target]; the original stays where it is.
  Future<void> copyEntry(int id, MealTarget target) => _database.write((txn) async {
    final row = await _entryRow(txn, id);
    if (row == null) return;
    final now = _now().millisecondsSinceEpoch;
    await txn.insert('food_entries', {
      ...row,
      'id': null,
      'meal_id': await _mealIdOf(txn, target),
      'created_at': now,
      'updated_at': now,
    });
  });

  Future<List<Meal>> _meals(DatabaseExecutor db, LocalDate from, LocalDate to) async {
    final rows = await db.query(
      'meals',
      where: 'date BETWEEN ? AND ?',
      whereArgs: [from.toString(), to.toString()],
      orderBy: 'date, time, id',
    );
    return rows.map(mealOf).toList();
  }

  Future<Row?> _entryRow(DatabaseExecutor db, int id) async {
    final rows = await db.query('food_entries', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : rows.first;
  }

  /// A [PendingMeal] id becomes the latest meal of that category and date, created if missing.
  Future<int> _resolveMealId(DatabaseExecutor db, int mealId) async {
    final pending = PendingMeal.fromMealId(mealId);
    if (pending == null) return mealId;
    final sameDay = await _meals(db, pending.date, pending.date);
    final existing = sameDay.where((m) => m.category == pending.category).lastOrNull;
    if (existing != null) return existing.id;
    final draft = MealDraft(
      category: pending.category,
      customName: null,
      date: pending.date,
      time: LocalTime.fromDateTime(_now()),
    );
    return db.insert('meals', mealColumns(draft));
  }

  Future<int> _mealIdOf(DatabaseExecutor db, MealTarget target) async => switch (target) {
    ExistingMeal(:final mealId) => mealId,
    NewMeal(:final draft) => await db.insert('meals', mealColumns(draft)),
  };

  /// The saved food for a draft: the given [FoodEntryDraft.foodId] (saved
  /// beforehand by the catalog), otherwise an identical manual food or a new one.
  /// Imported foods are never recreated as manual.
  Future<int?> _findOrCreateFood(DatabaseExecutor db, FoodEntryDraft draft, int now) async {
    if (draft.foodId != null) return draft.foodId;
    if (draft.source != FoodSource.manual) return null;
    final name = draft.foodName.trim();
    final facts = draft.per100;
    final match = {
      'energy_kcal_100g': facts.energyKcal,
      'protein_g_100g': facts.protein,
      'carbs_g_100g': facts.carbs,
      'fat_g_100g': facts.fat,
      'fiber_g_100g': facts.fiber,
      'nutrition_unit': draft.nutritionUnit.dbName,
      'density_g_per_ml': draft.densityGPerMl,
    };
    // Null arguments are not allowed, so unknown values are matched with IS NULL.
    final conditions = [for (final e in match.entries) e.value == null ? '${e.key} IS NULL' : '${e.key} = ?'];
    final existing = await db.query(
      'foods',
      columns: ['id'],
      where: "source = 'MANUAL' AND brand IS NULL AND name = ? COLLATE NOCASE AND ${conditions.join(' AND ')}",
      whereArgs: [name, ...match.values.nonNulls],
      limit: 1,
    );
    if (existing.isNotEmpty) return existing.first['id'] as int;
    return db.insert('foods', {
      ...factsColumns(facts),
      'name': name,
      'nutrition_unit': draft.nutritionUnit.dbName,
      'density_g_per_ml': draft.densityGPerMl,
      'source': FoodSource.manual.dbName,
      'last_used_at': now,
      'created_at': now,
      'updated_at': now,
    });
  }

  Row _entryColumns(FoodEntryDraft draft, int? foodId) => {
    ...factsColumns(draft.per100),
    'food_id': foodId,
    'quantity_g': draft.quantity,
    'quantity_unit': draft.quantityUnit.dbName,
    'nutrition_unit': draft.nutritionUnit.dbName,
    'density_g_per_ml': draft.densityGPerMl,
    'food_name': draft.foodName.trim(),
    'food_brand': draft.brand,
    'source': draft.source.dbName,
  };
}
