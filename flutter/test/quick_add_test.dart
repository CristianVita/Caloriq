import 'dart:io';

import 'package:caloriq/data/backup.dart';
import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_catalog_repository.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/generic_food_catalog.dart';
import 'package:caloriq/data/kotlin_import.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/domain/calorie_stats.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/meal.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:caloriq/domain/reminders.dart';
import 'package:caloriq/network/food_database_api.dart';
import 'package:caloriq/ui/app.dart';
import 'package:caloriq/ui/app_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _OfflineApi implements FoodDatabaseApi {
  @override
  Future<List<RemoteProduct>> search(String text, {required bool romaniaOnly, required int limit}) async => const [];

  @override
  Future<RemoteProduct?> findByBarcode(String barcode) async => null;
}

const _oats = NutritionFacts(energyKcal: 370, protein: 13, carbs: 60, fat: 7);

FoodEntryDraft _portion(LocalDate date, double grams) => FoodEntryDraft(
  foodName: 'Oats',
  per100: _oats,
  quantity: grams,
  mealId: PendingMeal(MealCategory.breakfast, date).toMealId(),
);

void main() {
  setUpAll(sqfliteFfiInit);

  final day = LocalDate(2026, 3, 10);

  test('the last amount, the previous meal and saved meals are logged again', () async {
    final factory = databaseFactoryFfi;
    final database = await CaloriqDatabase.open(inMemoryDatabasePath, factory: factory);
    addTearDown(database.close);
    var clock = DateTime(2026, 3, 8);
    final log = FoodLogRepository(database, clock: () => clock);
    await log.logFood(_portion(day.plusDays(-2), 40));
    clock = DateTime(2026, 3, 9);
    await log.logFood(_portion(day.plusDays(-1), 55));

    final entry = (await log.entries(day.plusDays(-1), day.plusDays(-1))).single;
    expect((await log.lastPortion(entry.foodId!))!.quantity, 55);

    final today = PendingMeal(MealCategory.breakfast, day).toMealId();
    final previous = (await log.previousMeal(today))!;
    expect(previous.meal.date, day.plusDays(-1));
    expect(await log.previousMeal(PendingMeal(MealCategory.lunch, day).toMealId()), isNull);

    await log.saveMeal(previous.meal.id, ' My breakfast ');
    final saved = (await log.savedMeals()).single;
    expect(saved.name, 'My breakfast');
    await log.deleteMeal(previous.meal.id);
    await log.addPortions(saved.entries, today);
    final added = (await log.entries(day, day)).single;
    expect((added.quantity, added.per100.energyKcal, added.foodId), (55, 370, entry.foodId));

    // A food that no longer exists does not stop the meal from being added.
    await database.db.delete('foods');
    await log.addPortions(saved.entries, today);
    expect((await log.entries(day, day)).last.foodId, isNull);

    final temp = await Directory.systemTemp.createTemp('quick_add_test');
    addTearDown(() => temp.delete(recursive: true));
    final file = await File('${temp.path}/b.db').writeAsBytes(await createBackup(database, const {}, factory: factory));
    await log.deleteSavedMeal(saved.id);
    await importKotlinDatabase(database, file.path, replace: true, factory: factory);
    expect((await log.savedMeals()).single.name, 'My breakfast');
  });

  test('calories are averaged over finished days with food', () {
    NutrientTotal kcal(double v) => NutrientTotal(v, isComplete: true);
    final stats = calorieStats({day: kcal(900), day.plusDays(-1): kcal(1500), day.plusDays(-3): kcal(2100)}, day, 7, 1700);
    expect((stats.average, stats.days, stats.withinGoal), (1800, 2, 1));
    expect(calorieStats(const {}, day, 7, null).average, isNull);
  });

  test('reminders skip meals already logged and times already past', () {
    final list = upcomingReminders(
      {MealCategory.breakfast: const LocalTime(9, 0), MealCategory.lunch: const LocalTime(13, 0)},
      {(day, MealCategory.lunch)},
      DateTime(2026, 3, 10, 10),
      days: 2,
    );
    expect([for (final r in list) (r.category, r.at)], [
      (MealCategory.breakfast, DateTime(2026, 3, 11, 9)),
      (MealCategory.lunch, DateTime(2026, 3, 11, 13)),
    ]);
    expect(list.map((r) => r.id).toSet(), hasLength(2));
  });

  testWidgets('yesterday is repeated, saved and shown in the statistics', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final database = await CaloriqDatabase.open(inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    addTearDown(database.close);
    final today = LocalDate.fromDateTime(DateTime.now());
    final log = FoodLogRepository(database);
    await log.logFood(_portion(today.plusDays(-1), 100));
    final preferences = await PreferencesRepository.load();
    await tester.pumpWidget(
      CaloriqApp(
        services: AppServices(
          database: database,
          log: log,
          catalog: FoodCatalogRepository(
            database,
            _OfflineApi(),
            GenericFoodCatalog(() async => File(GenericFoodCatalog.asset).readAsStringSync()),
          ),
          preferences: preferences,
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder.last);
      await tester.pumpAndSettle();
      await tester.tap(finder.last);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Diary'));
    await tap(find.byTooltip('Previous day'));
    await tap(find.byTooltip('Meal options'));
    await tap(find.text('Save as a saved meal'));
    await tester.enterText(find.byType(TextField), 'Porridge');
    await tap(find.text('Save'));
    // The date is above what was scrolled to.
    await tester.drag(find.byType(ListView).last, const Offset(0, 1000));
    await tester.pumpAndSettle();
    await tap(find.byTooltip('Next day'));
    await tap(find.byTooltip('Add'));
    await tap(find.text('Food'));
    // Today's suggested meal depends on the hour; choose breakfast.
    await tap(find.byIcon(Icons.arrow_drop_down));
    await tap(find.text('Breakfast'));
    expect(find.text('Porridge'), findsOneWidget);
    await tap(find.text("Repeat yesterday's breakfast"));
    expect((await log.entries(today, today)).single.quantity, 100);

    // The amount is filled in from the last time.
    await tap(find.byTooltip('Add'));
    await tap(find.text('Food'));
    await tap(find.text('Oats'));
    expect(find.widgetWithText(TextField, '100'), findsOneWidget);
    await tap(find.byType(BackButton));
    await tap(find.byType(BackButton));

    await tap(find.text('Progress'));
    expect(find.text('370 kcal'), findsOneWidget);
    await tap(find.text('Settings'));
    await tap(find.descendant(of: find.widgetWithText(Row, 'Dinner'), matching: find.byType(Switch)));
    expect(preferences.value.reminders, {MealCategory.dinner: const LocalTime(20, 0)});
    expect(tester.takeException(), isNull);
  });
}
