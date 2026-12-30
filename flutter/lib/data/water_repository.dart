import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../domain/dates.dart';
import 'database.dart';

/// Water drunk per day, in ml.
class WaterRepository {
  WaterRepository(this._database);

  final CaloriqDatabase _database;

  Future<int> drunk(LocalDate date) => _read(_database.db, date);

  Stream<int> watch(LocalDate date) => _database.watch(() => drunk(date));

  /// Adds [ml] (negative to take back) to the day; never below zero.
  Future<void> add(LocalDate date, int ml) => _database.write((txn) async {
    final total = math.max(0, await _read(txn, date) + ml);
    await txn.insert('water_entries', {'date': '$date', 'ml': total}, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  Future<int> _read(DatabaseExecutor db, LocalDate date) async {
    final rows = await db.query('water_entries', where: 'date = ?', whereArgs: ['$date']);
    return rows.isEmpty ? 0 : rows.first['ml'] as int;
  }
}
