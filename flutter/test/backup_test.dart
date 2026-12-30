import 'dart:io';

import 'package:caloriq/data/backup.dart';
import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/kotlin_import.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/goals.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:caloriq/domain/preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('a backup restores every row and setting into an empty app', () async {
    final factory = databaseFactoryFfi;
    final temp = await Directory.systemTemp.createTemp('backup_test');
    addTearDown(() => temp.delete(recursive: true));
    final source = await CaloriqDatabase.open('${temp.path}/source.db', factory: factory);
    addTearDown(source.close);
    await FoodLogRepository(source).logFood(
      const FoodEntryDraft(
        foodName: 'Egg',
        per100: NutritionFacts.unknown,
        quantity: 60,
        mealId: -1,
        source: FoodSource.manual,
      ),
    );
    SharedPreferences.setMockInitialValues({});
    final preferences = await PreferencesRepository.load();
    await preferences.setTheme(AppTheme.dark);
    await preferences.setGoals(const DailyGoals(1700, 110, null, 55));

    final bytes = await createBackup(source, preferences.export(), factory: factory);
    final file = await File('${temp.path}/backup.db').writeAsBytes(bytes);

    final target = await CaloriqDatabase.open('${temp.path}/target.db', factory: factory);
    addTearDown(target.close);
    final result = await importKotlinDatabase(target, file.path, factory: factory);
    for (final table in ['foods', 'meals', 'food_entries']) {
      expect(await target.db.query(table), await source.db.query(table), reason: table);
    }
    expect(result.entries, 1);

    SharedPreferences.setMockInitialValues({});
    final restored = await PreferencesRepository.load();
    await restored.importKotlin(result.settings);
    expect(restored.value.theme, AppTheme.dark);
    expect(restored.export(), preferences.export());
  });
}
