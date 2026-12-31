import 'dart:io';

import 'package:caloriq/data/backup.dart';
import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_catalog_repository.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/generic_food_catalog.dart';
import 'package:caloriq/data/kotlin_import.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/data/weight_repository.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/meal.dart';
import 'package:caloriq/domain/weight.dart';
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

void main() {
  setUpAll(sqfliteFfiInit);

  final day = LocalDate(2026, 3, 1);

  test('changes are measured from the last weight old enough', () {
    final entries = [WeightEntry(day, 80), WeightEntry(day.plusDays(20), 79), WeightEntry(day.plusDays(30), 77.5)];
    expect(changeOver(entries, 7), closeTo(-1.5, 1e-9));
    expect(changeOver(entries, 30), closeTo(-2.5, 1e-9));
    expect(changeOver(entries, 31), isNull);
    expect(changeOver(const [], 7), isNull);
    expect(parseWeight('72,5'), 72.5);
    expect(parseWeight('7'), isNull);
    expect(parseWeight('abc'), isNull);
  });

  test('a day keeps one weight; editing may move it to another day', () async {
    final database = await CaloriqDatabase.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    addTearDown(database.close);
    final weights = WeightRepository(database);
    await weights.save(WeightEntry(day, 80));
    await weights.save(WeightEntry(day, 79.5));
    expect(await weights.all(), [WeightEntry(day, 79.5)]);
    await weights.save(WeightEntry(day.plusDays(-1), 81), previous: day);
    expect(await weights.all(), [WeightEntry(day.plusDays(-1), 81)]);
    await weights.delete(day.plusDays(-1));
    expect(await weights.all(), isEmpty);
  });

  test('a version 4 database is upgraded in place, and backups carry the weights', () async {
    final factory = databaseFactoryFfi;
    final temp = await Directory.systemTemp.createTemp('weight_test');
    addTearDown(() => temp.delete(recursive: true));
    final path = '${temp.path}/app.db';

    // What an installed app has before the update.
    var database = await CaloriqDatabase.open(path, factory: factory);
    await FoodLogRepository(database)
        .createMeal(MealDraft(category: MealCategory.lunch, customName: null, date: day, time: const LocalTime(12, 0)));
    await database.db.execute('DROP TABLE weight_entries');
    await database.db.execute('DROP TABLE saved_meals');
    await database.db.execute('DROP TABLE water_entries');
    await database.db.execute('DROP TABLE recipes');
    await database.db.execute('DROP TABLE activity_entries');
    await database.db.execute('DROP TABLE activity_plans');
    await database.db.setVersion(CaloriqDatabase.kotlinVersion);
    await database.close();
    final oldBackup = await File(path).copy('${temp.path}/old.db');

    database = await CaloriqDatabase.open(path, factory: factory);
    addTearDown(database.close);
    expect(await database.db.query('meals'), hasLength(1));
    final weights = WeightRepository(database);
    await weights.save(WeightEntry(day, 80));

    final backup = await File('${temp.path}/new.db')
        .writeAsBytes(await createBackup(database, const {}, factory: factory));
    await weights.save(WeightEntry(day, 70));
    var result = await importKotlinDatabase(database, backup.path, replace: true, factory: factory);
    expect(result.weights, 1);
    expect(await weights.all(), [WeightEntry(day, 80)]);

    // A file without weights leaves them alone.
    result = await importKotlinDatabase(database, oldBackup.path, replace: true, factory: factory);
    expect(result.weights, 0);
    expect(await weights.all(), [WeightEntry(day, 80)]);
  });

  testWidgets('a weight is added, shown with its change and deleted', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final database = await CaloriqDatabase.open(inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    addTearDown(database.close);
    final today = LocalDate.fromDateTime(DateTime.now());
    await WeightRepository(database).save(WeightEntry(today.plusDays(-10), 80));
    await tester.pumpWidget(
      CaloriqApp(
        services: AppServices(
          database: database,
          log: FoodLogRepository(database),
          catalog: FoodCatalogRepository(
            database,
            _OfflineApi(),
            GenericFoodCatalog(() async => File(GenericFoodCatalog.asset).readAsStringSync()),
          ),
          preferences: await PreferencesRepository.load(),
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

    await tap(find.text('Progress'));
    await tap(find.text('Add weight'));
    await tester.enterText(find.byType(TextField), '5');
    await tap(find.text('Save'));
    expect(find.text('Enter a weight between 20 and 400 kg.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '78,8');
    await tap(find.text('Save'));

    expect(find.text('78.8 kg'), findsNWidgets(2));
    expect(find.text('−1.2 kg'), findsNWidgets(2)); // 7 days and since start
    expect(tester.takeException(), isNull);

    await tap(find.byTooltip('Delete weight').first);
    await tap(find.text('Delete'));
    expect(find.text('78.8 kg'), findsNothing);
  });
}
