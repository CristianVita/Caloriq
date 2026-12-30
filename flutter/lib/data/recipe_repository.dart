import 'dart:convert';

import '../domain/nutrition.dart';
import '../domain/recipe.dart';
import 'database.dart';
import 'rows.dart';

class RecipeRepository {
  RecipeRepository(this._database);

  final CaloriqDatabase _database;

  Future<List<Recipe>> all() async => [
    for (final row in await _database.db.query('recipes', orderBy: 'name COLLATE NOCASE, id'))
      Recipe(
        id: row['id'] as int,
        name: row['name'] as String,
        portions: row['portions'] as int,
        ingredients: [
          for (final item in (jsonDecode(row['items'] as String) as List).cast<Map<String, Object?>>())
            Ingredient(
              name: item['name'] as String,
              quantity: (item['quantity'] as num).toDouble(),
              unit: MeasureUnit.fromDb(item['unit'] as String),
              per100: factsOf(item),
            ),
        ],
      ),
  ];

  Stream<List<Recipe>> watch() => _database.watch(all);

  /// Creates the recipe, or replaces the one with [id]. Portions already in the diary keep their values.
  Future<void> save({int? id, required String name, required int portions, required List<Ingredient> ingredients}) =>
      _database.write((txn) async {
        final row = {
          'name': name.trim(),
          'portions': portions,
          'items': jsonEncode([
            for (final i in ingredients)
              {'name': i.name, 'quantity': i.quantity, 'unit': i.unit.dbName, ...factsColumns(i.per100)},
          ]),
        };
        if (id == null) {
          await txn.insert('recipes', row);
        } else {
          await txn.update('recipes', row, where: 'id = ?', whereArgs: [id]);
        }
      });

  Future<void> delete(int id) => _database.write((txn) => txn.delete('recipes', where: 'id = ?', whereArgs: [id]));
}
