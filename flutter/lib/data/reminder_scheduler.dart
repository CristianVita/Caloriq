import 'package:flutter/widgets.dart';

import '../domain/dates.dart';
import '../domain/meal.dart';
import '../domain/reminders.dart';
import '../platform/notifications.dart';
import 'activity_repository.dart';
import 'food_log_repository.dart';
import 'preferences_repository.dart';

/// Keeps the scheduled notifications in step with the settings and the diary.
class ReminderScheduler {
  ReminderScheduler(this._log, this._preferences, this._activities, this._notifications);

  final ActivityRepository _activities;

  final FoodLogRepository _log;
  final PreferencesRepository _preferences;
  final Notifications _notifications;
  Future<void> _queue = Future.value();

  /// Refreshes now, after every change and when the app comes back.
  void start() {
    _preferences.addListener(refresh);
    AppLifecycleListener(onResume: refresh);
    final today = LocalDate.fromDateTime(DateTime.now());
    // Emits now and after every write to the database.
    _log.watchEntries(today, today.plusDays(14)).listen((_) => refresh());
  }

  /// Runs one refresh at a time, so two never interleave.
  void refresh() => _queue = _queue.then((_) => _refresh()).catchError((Object error) {
    debugPrint('Reminders were not scheduled: $error');
  });

  Future<void> _refresh() async {
    final times = _preferences.value.reminders;
    final now = DateTime.now();
    final from = LocalDate.fromDateTime(now);
    final to = from.plusDays(14);
    final meals = {for (final m in await _log.meals(from, to)) m.id: m};
    final logged = <(LocalDate, MealCategory)>{
      for (final e in await _log.entries(from, to))
        if (meals[e.mealId] case final meal?) (meal.date, meal.category),
    };
    final reminders = upcomingReminders(times, logged, now);

    await _activities.extendPlans(from);
    final questions = [
      for (final entry in await _activities.planned(from))
        if (entry.date.atTime(entry.askAt!) case final at when at.isAfter(now))
          ActivityQuestion(entry.id, entry.name, at),
    ];
    // iOS keeps at most 64 pending notifications.
    await _notifications.replaceAll(reminders, questions.take(64 - reminders.length).toList());
  }
}
