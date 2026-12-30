import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../domain/activity.dart';
import '../domain/dates.dart';
import '../domain/nutrition.dart';
import 'activity_repository.dart';
import 'database.dart';
import 'food_log_repository.dart';
import 'preferences_repository.dart';

const _channel = MethodChannel('caloriq/platform');

/// Sends today's figures to the Android home screen widget.
class WidgetUpdater {
  WidgetUpdater(this._database, this._log, this._preferences);

  final CaloriqDatabase _database;
  final FoodLogRepository _log;
  final PreferencesRepository _preferences;

  /// Updates now, after every change and when the app comes back.
  void start() {
    _preferences.addListener(update);
    AppLifecycleListener(onResume: update);
    _database.watch(() async => 0).listen((_) => update());
  }

  Future<void> update() async {
    try {
      await _channel.invokeMethod('updateWidget', await figures(LocalDate.fromDateTime(DateTime.now())));
    } on Exception catch (error) {
      debugPrint('The widget was not updated: $error');
    }
  }

  /// What the widget shows for [date]; a missing value is one that is not set or not known.
  Future<Map<String, Object?>> figures(LocalDate date) async {
    final totals = NutritionTotals.of([for (final e in await _log.entries(date, date)) e.nutrition]);
    final goals = _preferences.value.goals;
    var goal = goals?.energyKcal;
    if (goal != null && _preferences.value.addBurned) {
      goal += burnedTotal(await ActivityRepository(_database).on(date));
    }
    return {
      'date': '$date',
      'eaten': totals.energyKcal.value,
      'complete': totals.energyKcal.isComplete,
      'goal': goal,
      'protein': totals.protein.value,
      'carbs': totals.carbs.value,
      'fat': totals.fat.value,
      'proteinGoal': goals?.protein,
      'carbsGoal': goals?.carbs,
      'fatGoal': goals?.fat,
    };
  }
}
