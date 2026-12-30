import 'dart:io';

import 'package:caloriq/data/barcode_scan.dart';
import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_catalog_repository.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/generic_food_catalog.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:caloriq/network/food_database_api.dart';
import 'package:caloriq/platform/claude_app.dart';
import 'package:caloriq/platform/meal_photo.dart';
import 'package:caloriq/ui/app.dart';
import 'package:caloriq/ui/app_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Api implements FoodDatabaseApi {
  RemoteProduct? online;
  FoodLookupException? failure;
  var lookups = 0;

  @override
  Future<List<RemoteProduct>> search(String text, {required bool romaniaOnly, required int limit}) async => const [];

  @override
  Future<RemoteProduct?> findByBarcode(String barcode) async {
    lookups++;
    if (failure != null) throw failure!;
    return online;
  }
}

class _Claude extends ClaudeApp {
  String? prompt;
  var installed = true;

  @override
  Future<bool> send(String prompt, {Uint8List? photo, Rect? origin}) async {
    this.prompt = prompt;
    return installed;
  }
}

Future<FoodCatalogRepository> _catalog(CaloriqDatabase database, FoodDatabaseApi api) async => FoodCatalogRepository(
  database,
  api,
  GenericFoodCatalog(() async => File(GenericFoodCatalog.asset).readAsStringSync()),
);

void main() {
  setUpAll(sqfliteFfiInit);

  Future<CaloriqDatabase> open() => CaloriqDatabase.open(inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);

  test('a scanned code is checked, looked up once and found among saved foods first', () async {
    final database = await open();
    addTearDown(database.close);
    final api = _Api();
    final catalog = await _catalog(database, api);
    final scan = BarcodeScan(catalog);

    await scan.detected('5901234123450'); // wrong check digit
    expect(scan.value, isA<Scanning>());

    await scan.detected('5901234123457');
    expect((scan.value as Unresolved).failure, isNull);
    await scan.detected('5901234123457');
    expect(api.lookups, 1);

    // Another code, scanned while offline, can be retried.
    api.failure = const NoConnection();
    scan.scanAgain();
    await scan.detected('4006381333931');
    expect((scan.value as Unresolved).failure, isA<NoConnection>());
    api.failure = null;
    await scan.retry();
    expect((scan.value as Unresolved).failure, isNull);

    final id = await catalog.saveManualFood(
      barcode: '5901234123457',
      name: 'Biscuits',
      per100: NutritionFacts.unknown,
      unit: MeasureUnit.gram,
      density: null,
    );
    scan.scanAgain();
    await scan.detected('5901234123457');
    expect((scan.value as Found).foodId, id);
    expect(api.lookups, 3);
  });

  test('a meal photo is turned upright, shrunk and stripped of its location', () {
    final source = img.Image(width: 2000, height: 1000);
    source.exif.imageIfd.orientation = 6; // the camera was held upright
    source.exif.gpsIfd['GPSLatitudeRef'] = 'N';
    final jpeg = prepareMealPhoto(img.encodeJpg(source))!;

    final result = img.decodeJpg(jpeg)!;
    expect((result.width, result.height), (800, 1600));
    expect(result.exif.gpsIfd.keys, isEmpty);
    expect(prepareMealPhoto(Uint8List.fromList([1, 2, 3])), isNull);
  });

  testWidgets('a described meal is sent to Claude and the pasted answer is saved', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    String? clipboard = 'nothing useful';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData' ? {'text': clipboard} : null,
    );
    final database = await open();
    addTearDown(database.close);
    final claude = _Claude()..installed = false;
    await tester.pumpWidget(
      CaloriqApp(
        services: AppServices(
          database: database,
          log: FoodLogRepository(database),
          catalog: await _catalog(database, _Api()),
          preferences: await PreferencesRepository.load(),
          claude: claude,
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    await tap('Diary');
    await tester.tap(find.byType(FloatingActionButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    await tap('Describe');
    await tester.enterText(find.byType(TextField).last, 'two eggs');
    await tester.pumpAndSettle();
    await tap('Send to Claude');
    expect(claude.prompt, contains('This is what I ate: two eggs'));
    expect(find.text('The Claude app is not installed.'), findsOneWidget);

    await tap('Paste answer');
    expect(find.textContaining('No food list found'), findsOneWidget);
    clipboard = 'Here: [{"name": "Ou fiert", "grams": 120, "kcal_100g": 155, "protein_100g": 13}]';
    await tap('Paste answer');
    expect(find.text('Total: 186 kcal (estimate)'), findsOneWidget);
    await tap('Save');

    expect(find.text('Ou fiert'), findsOneWidget);
    expect(find.text('120 g'), findsOneWidget);
  });
}
