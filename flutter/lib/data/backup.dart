import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'database.dart';

const _tables = ['foods', 'meals', 'food_entries', 'weight_entries', 'saved_meals', 'water_entries', 'recipes', 'activity_entries', 'activity_plans'];

/// Everything the user entered, as one database file that "Restore backup"
/// reads: every food, meal, entry, weight,
/// saved meal, recipe, activity and glass of water, and [settings] in the table `kotlin_prefs`.
Future<Uint8List> createBackup(
  CaloriqDatabase database,
  Map<String, String> settings, {
  DatabaseFactory? factory,
}) async {
  // One transaction, so the tables agree with each other.
  final rows = await database.db.transaction(
    (txn) async => {for (final table in _tables) table: await txn.query(table, orderBy: 'rowid')},
  );

  final temp = await Directory.systemTemp.createTemp('caloriq_backup');
  try {
    final path = p.join(temp.path, CaloriqDatabase.fileName);
    final copy = await CaloriqDatabase.open(path, factory: factory);
    try {
      await copy.write((txn) async {
        for (final table in _tables) {
          for (final row in rows[table]!) {
            await txn.insert(table, row);
          }
        }
        await txn.execute('CREATE TABLE kotlin_prefs (key TEXT, value TEXT)');
        for (final MapEntry(:key, :value) in settings.entries) {
          await txn.insert('kotlin_prefs', {'key': key, 'value': value});
        }
      });
    } finally {
      await copy.close();
    }
    return await File(path).readAsBytes();
  } finally {
    await temp.delete(recursive: true);
  }
}
