import 'dart:io';

import 'package:caloriq/data/auto_backup.dart';
import 'package:caloriq/data/backup.dart';
import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/kotlin_import.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/data/recipe_repository.dart';
import 'package:caloriq/data/water_repository.dart';
import 'package:caloriq/data/widget_updater.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/goals.dart';
import 'package:caloriq/domain/meal.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:caloriq/domain/recipe.dart';
import 'package:caloriq/platform/backup_folder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _mince = Ingredient(
  name: 'Beef mince',
  quantity: 500,
  per100: NutritionFacts(energyKcal: 250, protein: 17, carbs: 0, fat: 20),
);
const _beans = Ingredient(name: 'Kidney beans', quantity: 400, per100: NutritionFacts(energyKcal: 110, protein: 7));
const _tomatoes = Ingredient(name: 'Tomatoes', quantity: 400, per100: NutritionFacts(energyKcal: 20, protein: 1));

class _Folder extends BackupFolder {
  _Folder();

  final written = <String, int>{};
  var broken = false;

  @override
  Future<void> write(String uri, String name, bytes, {required String prefix, required int keep}) async {
    if (broken) throw const FileSystemException('gone');
    written[name] = bytes.length;
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  final day = LocalDate(2026, 3, 10);
  late CaloriqDatabase database;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = await CaloriqDatabase.open(inMemoryDatabasePath);
  });
  tearDown(() => database.close());

  test('a portion of a recipe is its share of every ingredient', () async {
    final recipes = RecipeRepository(database);
    await recipes.save(name: ' Chili ', portions: 4, ingredients: [_mince, _beans, _tomatoes]);
    final chili = (await recipes.all()).single;

    expect(chili.name, 'Chili');
    expect(chili.portionGrams, 325);
    expect(chili.perPortion.energyKcal, closeTo((1250 + 440 + 80) / 4, 0.001));
    // Carbs are unknown for the beans, so the dish does not claim to know them.
    expect(chili.perPortion.carbs, isNull);

    final log = FoodLogRepository(database);
    await log.addPortions([chili.entry(2)], PendingMeal(MealCategory.dinner, day).toMealId());
    final eaten = (await log.entries(day, day)).single;
    expect(eaten.foodName, 'Chili');
    expect(eaten.quantity, 650);
    expect(eaten.nutrition.energyKcal, closeTo(885, 0.001));
    expect(await database.db.query('foods'), isEmpty);

    await recipes.save(id: chili.id, name: 'Chili', portions: 2, ingredients: [_mince]);
    expect((await recipes.all()).single.perPortion.energyKcal, closeTo(625, 0.001));
    expect((await log.entries(day, day)).single.nutrition.energyKcal, closeTo(885, 0.001));
    await recipes.delete(chili.id);
    expect(await recipes.all(), isEmpty);
  });

  test('water is counted per day and never goes below zero', () async {
    final water = WaterRepository(database);
    await water.add(day, 250);
    await water.add(day, 250);
    await water.add(day.plusDays(1), -250);
    expect(await water.drunk(day), 500);
    expect(await water.drunk(day.plusDays(1)), 0);
  });

  test('water and recipes come back from a backup', () async {
    await WaterRepository(database).add(day, 750);
    await RecipeRepository(database).save(name: 'Chili', portions: 4, ingredients: [_mince]);
    final folder = Directory.systemTemp.createTempSync('caloriq_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/backup.db')..writeAsBytesSync(await createBackup(database, {}));

    final target = await CaloriqDatabase.open('${folder.path}/target.db');
    addTearDown(target.close);
    await importKotlinDatabase(target, file.path);

    expect(await WaterRepository(target).drunk(day), 750);
    expect((await RecipeRepository(target).all()).single.name, 'Chili');
  });

  test('the automatic backup writes one dated file and notes failures', () async {
    final preferences = await PreferencesRepository.load();
    final folder = _Folder();
    final backup = AutoBackup(database, preferences, folder);

    await backup.run();
    expect(folder.written, isEmpty);

    await preferences.setBackupFolder((uri: 'content://folder', name: 'Caloriq'));
    await backup.run();
    expect(folder.written.keys.single, 'caloriq-auto-${LocalDate.fromDateTime(DateTime.now())}.db');
    expect(preferences.value.lastBackup, isNotNull);
    expect(preferences.value.backupFailed, isFalse);
    expect(preferences.export().keys, isNot(contains('backup_folder_uri')));

    folder.broken = true;
    await backup.run();
    expect(preferences.value.backupFailed, isTrue);
  });

  test('the widget gets the figures of the day', () async {
    final preferences = await PreferencesRepository.load();
    await preferences.setGoals(const DailyGoals(1700, 110, 100, 55));
    final log = FoodLogRepository(database);
    final chili = const Recipe(id: 0, name: 'Chili', portions: 1, ingredients: [_beans]).entry(1);
    await log.addPortions([chili], PendingMeal(MealCategory.lunch, day).toMealId());

    final figures = await WidgetUpdater(database, log, preferences).figures(day);

    expect(figures['eaten'], closeTo(440, 0.001));
    expect(figures['goal'], 1700);
    expect(figures['complete'], isTrue);
    expect(figures['carbs'], isNull);
  });
}
