import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/goals.dart';
import '../domain/preferences.dart';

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

  static UserPreferences _read(SharedPreferences store) {
    final kcal = store.getInt(_kcal);
    return UserPreferences(
      theme: AppTheme.values.firstWhere((t) => t.dbName == store.getString(_theme), orElse: () => AppTheme.system),
      useDynamicColor: store.getBool(_dynamicColor) ?? false,
      goals: kcal == null ? null : DailyGoals(kcal, store.getInt(_protein), store.getInt(_carbs), store.getInt(_fat)),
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

  /// The stored settings as text by key, for a backup; read back by [importKotlin].
  Map<String, String> export() => {
    for (final key in [_theme, _dynamicColor, _kcal, _protein, _carbs, _fat])
      if (_store.get(key) case final value?) key: '$value',
  };

  /// Takes over the settings of the Kotlin app, given as text by key. Unknown keys and unreadable values are ignored.
  Future<void> importKotlin(Map<String, String> settings) async {
    final theme = AppTheme.values.where((t) => t.dbName == settings[_theme]).firstOrNull;
    if (theme != null) await setTheme(theme);
    final dynamicColor = bool.tryParse(settings[_dynamicColor] ?? '');
    if (dynamicColor != null) await setUseDynamicColor(dynamicColor);
    final kcal = int.tryParse(settings[_kcal] ?? '');
    if (kcal != null) {
      int? grams(String key) => int.tryParse(settings[key] ?? '');
      await setGoals(DailyGoals(kcal, grams(_protein), grams(_carbs), grams(_fat)));
    }
  }
}
