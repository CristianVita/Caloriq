import 'package:sqflite/sqflite.dart';

import '../domain/dates.dart';
import '../domain/food.dart';
import '../domain/meal.dart';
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
