import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/dates.dart';
import '../domain/goals.dart';
import '../domain/meal.dart';
import '../domain/preferences.dart';
import '../domain/reminders.dart';

/// Small app settings (theme, daily targets), stored under the same keys as in the Kotlin app.
class PreferencesRepository extends ValueNotifier<UserPreferences> {
  PreferencesRepository._(this._store) : super(_read(_store));

  static Future<PreferencesRepository> load() async => PreferencesRepository._(await SharedPreferences.getInstance());

  final SharedPreferences _store;

  static const _theme = 'theme_mode';
  static const _dynamicColor = 'dynamic_color';
  static const _kcal = 'goal_kcal';
  static const _protein = 'goal_protein_g';
  static const _carbs = 'goal_carbs_g';
  static const _fat = 'goal_fat_g';
  static const _addBurned = 'add_burned';

  static const _backupUri = 'backup_folder_uri';
  static const _backupName = 'backup_folder_name';
  static const _backupLast = 'backup_last';
  static const _backupFailed = 'backup_failed';

  static String _reminder(MealCategory category) => 'reminder_${category.dbName}';

  static LocalTime? _time(String? text) {
    try {
      return text == null ? null : LocalTime.parse(text);
    } on FormatException {
      return null;
    }
  }

  static UserPreferences _read(SharedPreferences store) {
    final kcal = store.getInt(_kcal);
    return UserPreferences(
      theme: AppTheme.values.firstWhere((t) => t.dbName == store.getString(_theme), orElse: () => AppTheme.system),
      useDynamicColor: store.getBool(_dynamicColor) ?? false,
      goals: kcal == null ? null : DailyGoals(kcal, store.getInt(_protein), store.getInt(_carbs), store.getInt(_fat)),
      reminders: {
        for (final category in reminderMeals)
          category: ?_time(store.getString(_reminder(category))),
      },
      backupFolder: switch (store.getString(_backupUri)) {
        final uri? => (uri: uri, name: store.getString(_backupName) ?? ''),
        null => null,
      },
      lastBackup: DateTime.tryParse(store.getString(_backupLast) ?? ''),
      backupFailed: store.getBool(_backupFailed) ?? false,
      addBurned: store.getBool(_addBurned) ?? false,
    );
  }

  Future<void> setTheme(AppTheme theme) async {
    await _store.setString(_theme, theme.dbName);
    value = _read(_store);
  }

  Future<void> setUseDynamicColor(bool enabled) async {
    await _store.setBool(_dynamicColor, enabled);
    value = _read(_store);
  }

  Future<void> setAddBurned(bool enabled) async {
    await _store.setBool(_addBurned, enabled);
    value = _read(_store);
  }

  /// Stores the targets; null removes them.
  Future<void> setGoals(DailyGoals? goals) async {
    final values = {_kcal: goals?.energyKcal, _protein: goals?.protein, _carbs: goals?.carbs, _fat: goals?.fat};
    for (final MapEntry(:key, :value) in values.entries) {
      if (value == null) {
        await _store.remove(key);
      } else {
        await _store.setInt(key, value);
      }
    }
    value = _read(_store);
  }

  /// Turns the reminder of [category] on at [time], or off with null.
  Future<void> setReminder(MealCategory category, LocalTime? time) async {
    if (time == null) {
      await _store.remove(_reminder(category));
    } else {
      await _store.setString(_reminder(category), '$time');
    }
    value = _read(_store);
  }

  /// Turns automatic backups on into [folder], or off with null. Not part of a backup itself.
  Future<void> setBackupFolder(({String uri, String name})? folder) async {
    if (folder == null) {
      await _store.remove(_backupUri);
      await _store.remove(_backupName);
    } else {
      await _store.setString(_backupUri, folder.uri);
      await _store.setString(_backupName, folder.name);
    }
    await _store.remove(_backupLast);
    await _store.remove(_backupFailed);
    value = _read(_store);
  }

  /// Notes an automatic backup made at [time], or with null that the last one failed.
  Future<void> setBackupResult(DateTime? time) async {
    if (time != null) await _store.setString(_backupLast, time.toIso8601String());
    await _store.setBool(_backupFailed, time == null);
    value = _read(_store);
  }

  /// The stored settings as text by key, for a backup; read back by [importKotlin].
  Map<String, String> export() => {
    for (final key in [_theme, _dynamicColor, _addBurned, _kcal, _protein, _carbs, _fat, ...reminderMeals.map(_reminder)])
      if (_store.get(key) case final value?) key: '$value',
  };

  /// Takes over the settings of the Kotlin app, given as text by key. Unknown keys and unreadable values are ignored.
  Future<void> importKotlin(Map<String, String> settings) async {
    final theme = AppTheme.values.where((t) => t.dbName == settings[_theme]).firstOrNull;
    if (theme != null) await setTheme(theme);
    final dynamicColor = bool.tryParse(settings[_dynamicColor] ?? '');
    if (dynamicColor != null) await setUseDynamicColor(dynamicColor);
    final addBurned = bool.tryParse(settings[_addBurned] ?? '');
    if (addBurned != null) await setAddBurned(addBurned);
    final kcal = int.tryParse(settings[_kcal] ?? '');
    if (kcal != null) {
      int? grams(String key) => int.tryParse(settings[key] ?? '');
      await setGoals(DailyGoals(kcal, grams(_protein), grams(_carbs), grams(_fat)));
    }
    for (final category in reminderMeals) {
      final time = _time(settings[_reminder(category)]);
      if (time != null) await setReminder(category, time);
    }
  }
}
