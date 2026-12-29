import 'dart:convert';
import 'dart:io';

import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_catalog_repository.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/generic_food_catalog.dart';
import 'package:caloriq/data/kotlin_import.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/goals.dart';
import 'package:caloriq/domain/meal.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:caloriq/domain/preferences.dart';
import 'package:caloriq/network/food_database_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _g = MeasureUnit.gram;
const _ml = MeasureUnit.milliliter;
final _day = LocalDate(2026, 12, 11);

/// The schema Room exported for the Kotlin app.
final _room =
    jsonDecode(
          File('../app/schemas/com.caloriq.app.core.database.CaloriqDatabase/4.json').readAsStringSync(),
        )['database']
        as Map<String, dynamic>;

/// A database file built the way Room builds it.
Future<void> _createRoomDatabase(String path, Future<void> Function(Database) fill) async {
  final db = await databaseFactoryFfi.openDatabase(path, options: OpenDatabaseOptions(singleInstance: false));
  for (final entity in _room['entities'] as List) {
    final table = entity['tableName'] as String;
    await db.execute((entity['createSql'] as String).replaceAll(r'${TABLE_NAME}', table));
    for (final index in entity['indices'] as List) {
      await db.execute((index['createSql'] as String).replaceAll(r'${TABLE_NAME}', table));
    }
  }
  for (final statement in _room['setupQueries'] as List) {
    await db.execute(statement as String);
  }
  await db.setVersion(4);
  await fill(db);
  await db.close();
}

class _FakeApi implements FoodDatabaseApi {
  var searchCalls = 0;
  var barcodeCalls = 0;
  FoodLookupException? failure;
  var romanian = <RemoteProduct>[];
  var world = <RemoteProduct>[];

  @override
  Future<List<RemoteProduct>> search(String text, {required bool romaniaOnly, required int limit}) async {
    searchCalls++;
    if (failure != null) throw failure!;
    return romaniaOnly ? romanian : world;
  }

  @override
  Future<RemoteProduct?> findByBarcode(String barcode) async {
    barcodeCalls++;
    if (failure != null) throw failure!;
    return [...romanian, ...world].where((p) => p.barcode == barcode).firstOrNull;
  }
}

const _facts = NutritionFacts(
  energyKcal: 64,
  protein: 3.3,
  carbs: 4.8,
  fat: 3.5,
  saturatedFat: 2.3,
  sugars: 4.8,
  salt: 0.1,
);

RemoteProduct _product(String code, String name, {bool ro = true, String brand = 'Brand', MeasureUnit? unit = _g}) =>
    RemoteProduct(
      barcode: code,
      name: name,
      brand: brand,
      imageUrl: 'https://x/$code.jpg',
      per100: _facts,
      sellsInRomania: ro,
      nutritionUnit: unit,
    );

void main() {
  sqfliteFfiInit();

  late CaloriqDatabase db;
  late _FakeApi api;
  late FoodCatalogRepository catalog;
  late FoodLogRepository log;
  var tick = DateTime(2026, 12, 11, 12);
  DateTime clock() => tick = tick.add(const Duration(milliseconds: 1));

  setUp(() async {
    db = await CaloriqDatabase.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    api = _FakeApi();
    catalog = FoodCatalogRepository(
      db,
      api,
      GenericFoodCatalog(() async => '1\tCeafă de porc\tPork neck\t259\t25.6\t0\t16.6\t0\t\t\t\tPork'),
      clock: clock,
    );
    log = FoodLogRepository(db, clock: clock);
  });
  tearDown(() => db.close());

  Future<int> meal({
    MealCategory category = MealCategory.breakfast,
    LocalDate? date,
    LocalTime time = const LocalTime(8, 30),
    String? name,
  }) => log.createMeal(MealDraft(category: category, customName: name, date: date ?? _day, time: time));

  FoodEntryDraft draft(int mealId, {String name = 'Oats', double grams = 40}) => FoodEntryDraft(
    foodName: name,
    per100: const NutritionFacts(energyKcal: 389, protein: 16.9, carbs: 66.3, fat: 6.9),
    quantity: grams,
    mealId: mealId,
  );

  Future<int> save(
    RemoteProduct product, {
    int? foodId,
    MeasureUnit unit = _g,
    double? density,
    NutritionFacts? per100,
  }) => catalog.saveFood(
    foodId: foodId,
    product: foodId == null ? product : null,
    name: product.name,
    brand: product.brand,
    per100: per100 ?? product.per100,
    unit: unit,
    density: density,
  );

  group('Schema', () {
    test('matches the Room schema of the Kotlin app', () async {
      final dir = await Directory.systemTemp.createTemp('caloriq_schema');
      final path = p.join(dir.path, 'room.db');
      await _createRoomDatabase(path, (_) async {});
      final room = await databaseFactoryFfi.openDatabase(path, options: OpenDatabaseOptions(singleInstance: false));
      for (final table in ['foods', 'meals', 'food_entries']) {
        for (final pragma in ['table_info', 'foreign_key_list']) {
          expect(await db.db.rawQuery('PRAGMA $pragma($table)'), await room.rawQuery('PRAGMA $pragma($table)'));
        }
        Future<Set<String>> indices(Database database) async => {
          for (final index in await database.rawQuery('PRAGMA index_list($table)'))
            '${index['name']} ${index['unique']} '
                '${(await database.rawQuery('PRAGMA index_info(${index['name']})')).map((c) => c['name']).join(',')}',
        };
        expect(await indices(db.db), await indices(room), reason: table);
      }
      await room.close();
      await dir.delete(recursive: true);
    });
  });

  group('Food log', () {
    test('moves an entry to a meal on another day', () async {
      final from = await meal();
      final to = await meal(category: MealCategory.lunch, date: _day.plusDays(1));
      final id = await log.logFood(draft(from));
      await log.moveEntry(id, ExistingMeal(to));
      expect((await log.getEntry(id))!.mealId, to);
      expect(await log.entries(_day, _day), isEmpty);
    });

    test('copies an entry into a new meal and keeps the original', () async {
      final from = await meal();
      final id = await log.logFood(draft(from));
      final next = _day.plusDays(1);
      await log.copyEntry(
        id,
        NewMeal(MealDraft(category: MealCategory.dinner, customName: null, date: next, time: const LocalTime(19, 0))),
      );
      final copy = (await log.entries(next, next)).single;
      expect(copy.foodName, 'Oats');
      expect(copy.quantity, 40);
      expect((await log.getEntry(id))!.mealId, from);
    });

    test('a pending meal is created once and reused', () async {
      final pending = PendingMeal(MealCategory.lunch, _day).toMealId();
      await log.logFood(draft(pending));
      await log.logFood(draft(pending, name: 'Milk'));
      final lunch = (await log.meals(_day, _day)).single;
      expect(lunch.category, MealCategory.lunch);
      expect((await log.entries(_day, _day)).map((e) => e.mealId), [lunch.id, lunch.id]);
    });

    test('logs an entry and reads it back with unknown fiber', () async {
      final entry = (await log.getEntry(await log.logFood(draft(await meal()))))!;
      expect(entry.foodName, 'Oats');
      expect(entry.nutrition.energyKcal, closeTo(155.6, 1e-9));
      expect(entry.nutrition.fiber, isNull);
    });

    test('an identical manual food is reused', () async {
      final mealId = await meal();
      final first = (await log.getEntry(await log.logFood(draft(mealId))))!;
      final second = (await log.getEntry(await log.logFood(draft(mealId, grams: 80))))!;
      expect(second.foodId, first.foodId);
    });

    test('an entry keeps its values when the food changes or is deleted', () async {
      final id = await log.logFood(draft(await meal()));
      final foodId = (await log.getEntry(id))!.foodId!;
      await db.db.rawUpdate("UPDATE foods SET name = 'Changed', energy_kcal_100g = 1 WHERE id = ?", [foodId]);
      expect((await log.getEntry(id))!.foodName, 'Oats');
      expect((await log.getEntry(id))!.per100.energyKcal, 389);

      await db.db.delete('foods', where: 'id = ?', whereArgs: [foodId]);
      final orphan = (await log.getEntry(id))!;
      expect(orphan.foodId, isNull);
      expect(orphan.per100.energyKcal, 389);
    });

    test('updates and deletes an entry', () async {
      final mealId = await meal();
      final id = await log.logFood(draft(mealId));
      await log.updateEntry(id, draft(mealId, grams: 120));
      expect((await log.getEntry(id))!.quantity, 120);
      await log.deleteEntry(id);
      expect(await log.getEntry(id), isNull);
    });

    test('several meals of one category are ordered by time', () async {
      await meal(category: MealCategory.snack, time: const LocalTime(16, 0), name: 'Late snack');
      await meal(category: MealCategory.dinner, time: const LocalTime(20, 0));
      await meal(category: MealCategory.snack, time: const LocalTime(10, 0));
      await meal(category: MealCategory.other, date: _day.plusDays(1));
      final meals = await log.meals(_day, _day);
      expect(meals.map((m) => m.time), const [LocalTime(10, 0), LocalTime(16, 0), LocalTime(20, 0)]);
      expect(meals[1].customName, 'Late snack');
      expect(await log.meals(_day, _day.plusDays(1)), hasLength(4));
    });

    test('updating a meal renames and reschedules it but keeps the foods', () async {
      final mealId = await meal();
      final entryId = await log.logFood(draft(mealId));
      await log.updateMeal(
        mealId,
        MealDraft(
          category: MealCategory.other,
          customName: '  Brunch  ',
          date: _day.plusDays(1),
          time: const LocalTime(11, 0),
        ),
      );
      final updated = (await log.getMeal(mealId))!;
      expect(updated.category, MealCategory.other);
      expect(updated.customName, 'Brunch');
      expect(updated.date, _day.plusDays(1));
      expect((await log.getEntry(entryId))!.mealId, mealId);

      await log.updateMeal(
        mealId,
        MealDraft(category: MealCategory.lunch, customName: '   ', date: _day, time: const LocalTime(12, 0)),
      );
      expect((await log.getMeal(mealId))!.customName, isNull);
    });

    test('deleting a meal deletes only its foods', () async {
      final a = await meal();
      final b = await meal(category: MealCategory.lunch, time: const LocalTime(12, 0));
      final inA = await log.logFood(draft(a));
      final inB = await log.logFood(draft(b));
      await log.deleteMeal(a);
      expect(await log.getMeal(a), isNull);
      expect(await log.getEntry(inA), isNull);
      expect((await log.getEntry(inB))!.mealId, b);
    });

    test('entries are selected by meal date, both ends included', () async {
      for (final offset in [-1, 0, 1]) {
        await log.logFood(draft(await meal(date: _day.plusDays(offset))));
      }
      expect(await log.entries(_day, _day), hasLength(1));
      expect(await log.entries(_day.plusDays(-1), _day.plusDays(1)), hasLength(3));
    });

    test('a watcher sees later writes', () async {
      final counts = <int>[];
      final subscription = log.watchMeals(_day, _day).listen((meals) => counts.add(meals.length));
      await pumpEventQueue();
      await meal();
      await pumpEventQueue();
      await subscription.cancel();
      expect(counts.first, 0);
      expect(counts.last, 1);
    });
  });

  group('Food catalog', () {
    test('Romanian products come first, without duplicates', () async {
      final a = _product('1', 'Lapte RO');
      api.romanian = [a];
      api.world = [_product('2', 'Milk DE', ro: false), a, _product('3', 'Lapte FR-RO')];
      expect((await catalog.searchOnline('lapte')).map((p) => p.barcode), ['1', '3', '2']);
    });

    test('repeated queries are served from the cache', () async {
      api.world = [_product('1', 'Lapte', ro: false)];
      await catalog.searchOnline('Lapte');
      await catalog.searchOnline('  lapte ');
      expect(api.searchCalls, 2); // one Romanian and one international request, once
      expect(await catalog.findOnline('1'), isNotNull); // the product screen reuses the search
      expect(api.barcodeCalls, 0);
    });

    test('short queries do not use the network', () async {
      expect(await catalog.searchOnline('la'), isEmpty);
      expect(api.searchCalls, 0);
    });

    test('a barcode query looks the product up', () async {
      api.world = [_product('5941355000688', 'Lapte')];
      expect((await catalog.searchOnline('5941355000688')).single.name, 'Lapte');
      expect(await catalog.searchOnline('5941355000000'), isEmpty);
    });

    test('offline fails only the online search; saved foods still work', () async {
      api.romanian = [_product('1', 'Brânză proaspătă')];
      final id = await save(api.romanian.first);
      api.failure = const NoConnection();
      await expectLater(catalog.searchOnline('branza'), throwsA(isA<NoConnection>()));
      expect((await catalog.searchLocal('branza')).single.id, id);
      expect((await catalog.getFoodByBarcode('1'))!.id, id);
    });

    test('a rate limit pauses further requests', () async {
      api.failure = const RateLimited();
      await expectLater(catalog.searchOnline('lapte'), throwsA(isA<RateLimited>()));
      final calls = api.searchCalls;
      api.failure = null;
      await expectLater(catalog.searchOnline('iaurt'), throwsA(isA<RateLimited>()));
      expect(api.searchCalls, calls);
    });

    test('saving the same barcode twice keeps one food', () async {
      final product = _product('1', 'Lapte');
      final first = await save(product);
      expect(await save(product), first);
      expect(await catalog.searchLocal(''), hasLength(1));
      final food = (await catalog.getFood(first))!;
      expect(food.source, FoodSource.openFoodFacts);
      expect(food.isCorrected, isFalse);
      expect(food.per100.salt, 0.1);
    });

    test('a correction is reused but never changes logged history', () async {
      final product = _product('1', 'Lapte');
      final mealId = await meal();
      FoodEntryDraft milk(int foodId, NutritionFacts facts, double grams) => FoodEntryDraft(
        foodName: 'Lapte',
        per100: facts,
        quantity: grams,
        mealId: mealId,
        foodId: foodId,
        brand: product.brand,
        source: FoodSource.openFoodFacts,
      );
      final foodId = await save(product);
      await log.logFood(milk(foodId, _facts, 200));

      const fixed = NutritionFacts(
        energyKcal: 70,
        protein: 3.3,
        carbs: 4.8,
        fat: 3.5,
        saturatedFat: 2.3,
        sugars: 4.8,
        salt: 0.1,
      );
      expect(await save(product, foodId: foodId, per100: fixed), foodId);
      await log.logFood(milk(foodId, fixed, 100));

      final food = (await catalog.getFood(foodId))!;
      expect(food.isCorrected, isTrue);
      expect(food.per100.energyKcal, 70);
      final entries = await log.entries(_day, _day);
      expect(entries.map((e) => e.per100.energyKcal).toList()..sort(), [64, 70]);
      expect(entries.every((e) => e.source == FoodSource.openFoodFacts && e.foodBrand == 'Brand'), isTrue);
      expect(entries.first.per100.saturatedFat, 2.3);
    });

    test('a millilitre food and its density are saved and snapshotted', () async {
      final product = _product('1', 'Lapte', unit: null);
      final mealId = await meal();
      // The unit was unknown; choosing it is not a correction.
      final foodId = await save(product, unit: _ml, density: 1.03);
      final food = (await catalog.getFood(foodId))!;
      expect(food.nutritionUnit, _ml);
      expect(food.isCorrected, isFalse);

      await log.logFood(
        FoodEntryDraft(
          foodName: 'Lapte',
          per100: _facts,
          quantity: 206,
          mealId: mealId,
          foodId: foodId,
          brand: 'Brand',
          source: FoodSource.openFoodFacts,
          quantityUnit: _g,
          nutritionUnit: _ml,
          densityGPerMl: 1.03,
        ),
      );
      // Adding or dropping a density on a saved food.
      await save(product, foodId: foodId, unit: _ml);
      final juice = _product('2', 'Suc');
      final other = await save(juice);
      await save(juice, foodId: other, density: 1.05);
      expect((await catalog.getFood(other))!.isCorrected, isFalse);
      // Changing the food later leaves the logged entry as it was.
      await save(product, foodId: foodId);
      final entry = (await log.entries(_day, _day)).single;
      expect(entry.quantityUnit, _g);
      expect(entry.nutritionUnit, _ml);
      expect(entry.quantity, 206);
      expect(entry.nutrition.energyKcal, closeTo(128, 1e-9)); // 206 g / 1.03 = 200 ml of 64 kcal per 100 ml
    });

    test('identical manual foods per gram and per millilitre stay separate', () async {
      final mealId = await meal();
      await log.logFood(FoodEntryDraft(foodName: 'Soup', per100: _facts, quantity: 100, mealId: mealId));
      await log.logFood(
        FoodEntryDraft(
          foodName: 'Soup',
          per100: _facts,
          quantity: 100,
          mealId: mealId,
          quantityUnit: _ml,
          nutritionUnit: _ml,
        ),
      );
      expect(await catalog.searchLocal('soup'), hasLength(2));
    });

    test('a manual food with a barcode is found by the next scan', () async {
      Future<int> cereal(String name) =>
          catalog.saveManualFood(barcode: '0036000291452', name: name, per100: _facts, unit: _g);
      final id = await cereal('Cereal');
      expect((await catalog.getFoodByBarcode('0036000291452'))!.id, id);
      expect((await catalog.getFoodByBarcode('036000291452'))!.id, id);
      expect((await catalog.getFood(id))!.source, FoodSource.manual);
      // Saving the same barcode again updates the food instead of adding one.
      expect(await cereal('Cereals'), id);
      expect((await catalog.searchLocal('')).single.name, 'Cereals');
      expect((await catalog.getFood(id))!.isCorrected, isFalse);
    });

    test('saved foods are listed most recent first and match the brand', () async {
      await save(_product('1', 'Iaurt'));
      await save(_product('2', 'Lapte', brand: 'Zuzu'));
      expect((await catalog.searchLocal('')).map((f) => f.name), ['Lapte', 'Iaurt']);
      expect((await catalog.searchLocal('ZUZU')).map((f) => f.name), ['Lapte']);
      expect(await catalog.getFoodByBarcode('999'), isNull);
    });

    test('a photo estimate is logged without becoming a saved food', () async {
      final mealId = await meal();
      final id = await log.logFood(
        FoodEntryDraft(foodName: 'Ceafa', per100: _facts, quantity: 180, mealId: mealId, source: FoodSource.aiEstimate),
      );
      final entry = (await log.getEntry(id))!;
      expect(entry.source, FoodSource.aiEstimate);
      expect(entry.foodId, isNull);
      expect(await catalog.searchLocal(''), isEmpty);
    });

    test('a basic food is saved once', () async {
      final basic = (await catalog.searchGeneric('ceafa')).single;
      Future<int> store() => catalog.saveFood(name: basic.nameRo, per100: basic.per100, unit: _g, basic: basic);
      final id = await store();
      expect(await store(), id);
      final saved = (await catalog.getFoodByExternalId(basic.id))!;
      expect(saved.source, FoodSource.usda);
      expect(saved.isCorrected, isFalse);
      expect(await catalog.searchLocal(''), hasLength(1));
    });
  });

  group('Import from the Kotlin app', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('caloriq_test'));
    tearDown(() => dir.delete(recursive: true));

    Future<String> kotlinFile() async {
      final path = p.join(dir.path, 'kotlin.db');
      await _createRoomDatabase(path, (room) async {
        await room.insert('foods', {
          'id': 7,
          'name': 'Brânză',
          'energy_kcal_100g': 98.5,
          'nutrition_unit': 'GRAM',
          'source': 'MANUAL',
          'created_at': 1000,
          'updated_at': 2000,
        });
        await room.insert('meals', {'id': 3, 'category': 'DINNER', 'date': '2026-12-11', 'time': '19:05'});
        await room.insert('food_entries', {
          'id': 11,
          'food_id': 7,
          'meal_id': 3,
          'quantity_g': 150.0,
          'food_name': 'Brânză',
          'energy_kcal_100g': 98.5,
          'source': 'MANUAL',
          'created_at': 1000,
          'updated_at': 1000,
        });
        await room.execute('CREATE TABLE kotlin_prefs (key TEXT PRIMARY KEY, value TEXT)');
        for (final entry in {'theme_mode': 'DARK', 'goal_kcal': '2100', 'goal_protein_g': '130'}.entries) {
          await room.insert('kotlin_prefs', {'key': entry.key, 'value': entry.value});
        }
      });
      return path;
    }

    Future<ImportResult> import(String path, {bool replace = false}) =>
        importKotlinDatabase(db, path, replace: replace, factory: databaseFactoryFfi);

    Matcher failsWith(ImportFailure reason) =>
        throwsA(isA<ImportException>().having((e) => e.reason, 'reason', reason));

    test('copies every row with its id, and the settings', () async {
      final path = await kotlinFile();
      final before = File(path).readAsBytesSync();
      final result = await import(path);
      expect((result.foods, result.meals, result.entries), (1, 1, 1));
      final entry = (await log.getEntry(11))!;
      expect(entry.foodId, 7);
      expect(entry.nutrition.energyKcal, closeTo(147.75, 1e-9));
      expect((await log.getMeal(3))!.time, const LocalTime(19, 5));
      expect(File(path).readAsBytesSync(), before);
      // New rows continue after the imported ids.
      expect(await meal(), 4);

      SharedPreferences.setMockInitialValues({});
      final preferences = await PreferencesRepository.load();
      await preferences.importKotlin(result.settings);
      expect(preferences.value.theme, AppTheme.dark);
      expect(preferences.value.goals, const DailyGoals(2100, 130, null, null));
    });

    test('does not overwrite existing data unless asked', () async {
      final path = await kotlinFile();
      final own = await meal();
      await expectLater(import(path), failsWith(ImportFailure.wouldOverwrite));
      expect((await log.getMeal(own)), isNotNull);
      await import(path, replace: true);
      expect((await log.meals(_day, _day)).single.id, 3);
    });

    test('refuses other files and other versions', () async {
      final junk = File(p.join(dir.path, 'junk.db'))..writeAsStringSync('not a database, just some text' * 20);
      await expectLater(import(junk.path), failsWith(ImportFailure.notACaloriqDatabase));
      final old = await kotlinFile();
      final room = await databaseFactoryFfi.openDatabase(old, options: OpenDatabaseOptions(singleInstance: false));
      await room.setVersion(3);
      await room.close();
      await expectLater(import(old), failsWith(ImportFailure.wrongVersion));
    });
  });
}
