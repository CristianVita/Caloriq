import 'package:sqflite/sqflite.dart';

import '../domain/dates.dart';
import '../domain/weight.dart';
import 'database.dart';

/// The weight diary: at most one weight a day.
class WeightRepository {
  const WeightRepository(this._database);

  final CaloriqDatabase _database;

  /// Oldest first.
  Future<List<WeightEntry>> all() async {
    final rows = await _database.db.query('weight_entries', orderBy: 'date');
    return [for (final row in rows) WeightEntry(LocalDate.parse(row['date'] as String), row['weight_kg'] as double)];
  }

  Stream<List<WeightEntry>> watch() => _database.watch(all);

  /// Saves the weight of a day, replacing that day's earlier one. [previous] is
  /// the day of the entry being edited, removed if the date was changed.
  Future<void> save(WeightEntry entry, {LocalDate? previous}) => _database.write((txn) async {
    if (previous != null && previous != entry.date) {
      await txn.delete('weight_entries', where: 'date = ?', whereArgs: [previous.toString()]);
    }
    await txn.insert('weight_entries', {
      'date': entry.date.toString(),
      'weight_kg': entry.kg,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  Future<void> delete(LocalDate date) =>
      _database.write((txn) => txn.delete('weight_entries', where: 'date = ?', whereArgs: [date.toString()]));
}
