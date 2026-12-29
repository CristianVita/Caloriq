import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'database.dart';

/// Thrown when a file cannot be imported; nothing has been changed then.
class ImportException implements Exception {
  const ImportException(this.reason);

  final ImportFailure reason;
}

enum ImportFailure { notACaloriqDatabase, wrongVersion, wouldOverwrite }

class ImportResult {
  const ImportResult({required this.foods, required this.meals, required this.entries, required this.settings});

  final int foods;
  final int meals;
  final int entries;

  /// Settings of the Kotlin app by key, if the file carries them (see PreferencesRepository.importKotlin).
  final Map<String, String> settings;
}

const _tables = ['foods', 'meals', 'food_entries'];

/// Copies every food, meal and entry of a Kotlin app database (Room version 4)
/// into [target], keeping the ids. Existing data is replaced only with [replace].
///
/// The Kotlin settings live outside its database; the file made for the move
/// holds them in an extra table `kotlin_prefs (key TEXT, value TEXT)`.
/// The source must be a single file: its write-ahead log already checkpointed.
Future<ImportResult> importKotlinDatabase(
  CaloriqDatabase target,
  String sourcePath, {
  bool replace = false,
  DatabaseFactory? factory,
}) async {
  // Work on a copy, so the user's file is never touched.
  final temp = await Directory.systemTemp.createTemp('caloriq_import');
  Database? source;
  try {
    final copy = await File(sourcePath).copy(p.join(temp.path, CaloriqDatabase.fileName));
    final rows = <String, List<Map<String, Object?>>>{};
    var settings = <String, String>{};
    try {
      source = await (factory ?? databaseFactory).openDatabase(
        copy.path,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      final version = await source.getVersion();
      final names = (await source.query('sqlite_master', columns: ['name'])).map((r) => r['name']).toSet();
      if (!names.containsAll(_tables)) throw const ImportException(ImportFailure.notACaloriqDatabase);
      if (version != CaloriqDatabase.version) throw const ImportException(ImportFailure.wrongVersion);
      for (final table in _tables) {
        rows[table] = await source.query(table, orderBy: 'id');
      }
      if (names.contains('kotlin_prefs')) {
        settings = {for (final r in await source.query('kotlin_prefs')) r['key'] as String: '${r['value']}'};
      }
    } on DatabaseException {
      throw const ImportException(ImportFailure.notACaloriqDatabase);
    }

    await target.write((txn) async {
      for (final table in _tables) {
        final count = Sqflite.firstIntValue(await txn.rawQuery('SELECT COUNT(*) FROM $table'))!;
        if (count > 0 && !replace) throw const ImportException(ImportFailure.wouldOverwrite);
      }
      for (final table in _tables.reversed) {
        await txn.delete(table);
      }
      for (final table in _tables) {
        for (final row in rows[table]!) {
          await txn.insert(table, row);
        }
      }
    });
    return ImportResult(
      foods: rows['foods']!.length,
      meals: rows['meals']!.length,
      entries: rows['food_entries']!.length,
      settings: settings,
    );
  } finally {
    await source?.close();
    await temp.delete(recursive: true);
  }
}
