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

  /// Done activities from [from] to [to], both included, oldest first.
  Future<List<ActivityEntry>> done(LocalDate from, LocalDate to) async {
    final rows = await _database.db.query(
      'activity_entries',
      where: 'done = 1 AND date BETWEEN ? AND ?',
      whereArgs: ['$from', '$to'],
      orderBy: 'date, id',
    );
    return [for (final row in rows) _entry(row)];
  }

  Stream<List<ActivityEntry>> watch(LocalDate date) => _database.watch(() => on(date));

  /// The latest entry of each activity done lately, newest first.
  Future<List<ActivityEntry>> recent({int limit = 5}) async {
    final rows = await _database.db.query(
      'activity_entries',
      where: 'done = 1',
      orderBy: 'date DESC, id DESC',
      limit: 200,
    );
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
      'plan': entry.planId,
      'ask_at': entry.askAt?.toString(),
    };
    if (entry.id == 0) {
      await txn.insert('activity_entries', values);
    } else {
      await txn.update('activity_entries', values, where: 'id = ?', whereArgs: [entry.id]);
    }
  });

  Future<ActivityEntry?> byId(int id) async {
    final rows = await _database.db.query('activity_entries', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _entry(rows.first);
  }

  /// The planned activities from [from] on that still wait to be asked about.
  Future<List<ActivityEntry>> planned(LocalDate from) async {
    final rows = await _database.db.query(
      'activity_entries',
      where: 'done = 0 AND ask_at IS NOT NULL AND date >= ?',
      whereArgs: ['$from'],
      orderBy: 'date, ask_at',
    );
    return [for (final row in rows) _entry(row)];
  }

  /// How far ahead a repeating plan shows up in the diary.
  static const planHorizonDays = 56;

  Future<void> addPlan(ActivityPlan plan, LocalDate today) async {
    await _database.write(
      (txn) => txn.insert('activity_plans', {
        'activity': plan.activityId,
        'name': plan.name,
        'weekdays': plan.weekdays.fold<int>(0, (mask, day) => mask | 1 << (day - 1)),
        'every': plan.every,
        'start': '${plan.start}',
        'generated': '${plan.start.plusDays(-1)}',
        'ask_at': '${plan.askAt}',
      }),
    );
    await extendPlans(today);
  }

  /// Adds the coming days of every plan to the diary. A day is added once, so
  /// one that was deleted does not come back. Writes only when there is one.
  Future<void> extendPlans(LocalDate today) async {
    final to = today.plusDays(planHorizonDays);
    final behind = await _database.db.query('activity_plans', where: 'generated < ?', whereArgs: ['$to']);
    if (behind.isEmpty) return;
    await _database.write((txn) async {
      // Read again inside the transaction, so two calls never add the same day.
      for (final row in await txn.query('activity_plans', where: 'generated < ?', whereArgs: ['$to'])) {
        final mask = row['weekdays'] as int;
        final plan = ActivityPlan(
          activityId: row['activity'] as String?,
          name: row['name'] as String,
          weekdays: {
            for (var day = 1; day <= 7; day++)
              if (mask & 1 << (day - 1) != 0) day,
          },
          every: row['every'] as int,
          start: LocalDate.parse(row['start'] as String),
          askAt: LocalTime.parse(row['ask_at'] as String),
        );
        for (final date in plan.dates(LocalDate.parse(row['generated'] as String).plusDays(1), to)) {
          await txn.insert('activity_entries', {
            'date': '$date',
            'activity': plan.activityId,
            'name': plan.name,
            'level': '',
            'minutes': 30,
            'kcal': 0,
            'done': 0,
            'plan': row['id'],
            'ask_at': '${plan.askAt}',
          });
        }
        await txn.update('activity_plans', {'generated': '$to'}, where: 'id = ?', whereArgs: [row['id']]);
      }
    });
  }

  /// Stops the plan of [entry] and drops its days from that one on.
  Future<void> deleteFrom(ActivityEntry entry) => _database.write((txn) async {
    await txn.delete(
      'activity_entries',
      where: 'plan = ? AND date >= ? AND done = 0',
      whereArgs: [entry.planId, '${entry.date}'],
    );
    await txn.delete('activity_plans', where: 'id = ?', whereArgs: [entry.planId]);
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
    planId: row['plan'] as int?,
    askAt: row['ask_at'] == null ? null : LocalTime.parse(row['ask_at'] as String),
  );
}
