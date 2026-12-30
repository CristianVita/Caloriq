import '../domain/activity.dart';
import '../domain/dates.dart';
import 'database.dart';

/// The logged sport and other activities.
class ActivityRepository {
  ActivityRepository(this._database);

  final CaloriqDatabase _database;

  /// In the order they were added.
  Future<List<ActivityEntry>> on(LocalDate date) async {
    final rows = await _database.db.query('activity_entries', where: 'date = ?', whereArgs: ['$date'], orderBy: 'id');
    return [for (final row in rows) _entry(row)];
  }

  Stream<List<ActivityEntry>> watch(LocalDate date) => _database.watch(() => on(date));

  /// The latest entry of each activity done lately, newest first.
  Future<List<ActivityEntry>> recent({int limit = 5}) async {
    final rows = await _database.db.query('activity_entries', orderBy: 'date DESC, id DESC', limit: 200);
    final latest = <String, ActivityEntry>{};
    for (final entry in rows.map(_entry)) {
      latest.putIfAbsent(entry.activityId ?? 'custom ${entry.name}', () => entry);
    }
    return [...latest.values.take(limit)];
  }

  /// Adds [entry], or replaces the one with its id.
  Future<void> save(ActivityEntry entry) => _database.write((txn) async {
    final values = {
      'date': '${entry.date}',
      'activity': entry.activityId,
      'name': entry.name,
      'level': entry.level,
      'minutes': entry.minutes,
      'kcal': entry.kcal,
      'done': entry.done ? 1 : 0,
    };
    if (entry.id == 0) {
      await txn.insert('activity_entries', values);
    } else {
      await txn.update('activity_entries', values, where: 'id = ?', whereArgs: [entry.id]);
    }
  });

  Future<void> delete(int id) =>
      _database.write((txn) => txn.delete('activity_entries', where: 'id = ?', whereArgs: [id]));

  ActivityEntry _entry(Map<String, Object?> row) => ActivityEntry(
    id: row['id'] as int,
    date: LocalDate.parse(row['date'] as String),
    activityId: row['activity'] as String?,
    name: row['name'] as String,
    level: row['level'] as String,
    minutes: row['minutes'] as int,
    kcal: (row['kcal'] as num).toDouble(),
    done: row['done'] == 1,
  );
}
