import 'dart:io';

import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_catalog_repository.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/generic_food_catalog.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/domain/activity.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/weight.dart';
import 'package:caloriq/domain/preferences.dart';
import 'package:caloriq/network/food_database_api.dart';
import 'package:caloriq/platform/notifications.dart';
import 'package:caloriq/ui/app.dart';
import 'package:caloriq/ui/app_scope.dart';
import 'package:caloriq/ui/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _OfflineApi implements FoodDatabaseApi {
  @override
  Future<List<RemoteProduct>> search(String text, {required bool romaniaOnly, required int limit}) async =>
      throw const NoConnection();

  @override
  Future<RemoteProduct?> findByBarcode(String barcode) async => throw const NoConnection();
}

void main() {
  setUpAll(sqfliteFfiInit);

  late AppServices services;

  Future<void> start(WidgetTester tester, {Notifications? notifications}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final database = await CaloriqDatabase.open(inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    addTearDown(database.close);
    services = AppServices(
      database: database,
      log: FoodLogRepository(database),
      catalog: FoodCatalogRepository(
        database,
        _OfflineApi(),
        GenericFoodCatalog(() async => File(GenericFoodCatalog.asset).readAsStringSync()),
      ),
      preferences: await PreferencesRepository.load(),
      notifications: notifications,
    );
    await tester.pumpWidget(CaloriqApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.pumpAndSettle();
    await tester.tap(finder.last);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    final field = find.widgetWithText(TextField, label);
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  /// The fields of the nutrition table have their names beside them.
  Future<void> nutrient(WidgetTester tester, String label, String text) async {
    final field = find.descendant(of: find.widgetWithText(Row, label), matching: find.byType(TextField));
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  Future<void> addManualFood(WidgetTester tester) async {
    await tap(tester, find.byType(FloatingActionButton));
    await tap(tester, find.text('Food'));
    await tap(tester, find.text('Manual'));
    await type(tester, 'Food name', 'Test bread');
    await tap(tester, find.text('Per 100 g'));
    await nutrient(tester, 'Calories *', '250');
    await nutrient(tester, 'Fat *', '3');
    await nutrient(tester, 'Carbohydrates *', '48');
    await nutrient(tester, 'Protein *', '9');
    await type(tester, 'Amount consumed', '80');
    await tap(tester, find.text('Save'));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// The message is below the cards, out of view until scrolled to.
  Future<void> expectEmptyToday(WidgetTester tester) async {
    await tester.scrollUntilVisible(find.text('Your day starts here'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Your day starts here'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
  }

  testWidgets('a manual food is logged, edited, copied and deleted', (tester) async {
    await start(tester);
    await expectEmptyToday(tester);

    await tap(tester, find.text('Diary'));
    expect(find.text('No meals on this day'), findsOneWidget);
    await addManualFood(tester);

    // Saving returns to the diary.
    expect(find.text('Test bread'), findsOneWidget);
    expect(find.text('80 g'), findsOneWidget);
    expect(find.text('200 kcal'), findsWidgets);

    await tap(tester, find.text('Test bread'));
    expect(find.text('Edit entry'), findsOneWidget);
    await type(tester, 'Amount consumed', '100');
    await tap(tester, find.text('Save'));
    expect(find.text('100 g'), findsOneWidget);

    await tap(tester, find.byTooltip('Edit Test bread'));
    await tap(tester, find.text('Copy to another meal'));
    await tap(tester, find.text('New: Snack'));
    expect(find.text('Food copied'), findsOneWidget);
    expect(find.text('Test bread'), findsNWidgets(2));

    await tap(tester, find.text('Test bread'));
    await tap(tester, find.byTooltip('Delete'));
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(find.text('Test bread'), findsOneWidget);

    // The saved food is offered again, without typing anything.
    await tap(tester, find.byType(FloatingActionButton));
    await tap(tester, find.text('Food'));
    expect(find.text('RECENT FOODS'), findsOneWidget);
    expect(find.text('Test bread'), findsOneWidget);
  });

  testWidgets('a planned session is confirmed with how hard it was', (tester) async {
    await start(tester);
    final today = LocalDate.fromDateTime(DateTime.now());
    await services.weights.save(WeightEntry(today, 80));
    await services.activities.save(
      ActivityEntry(date: today, activityId: 'aikido', name: 'Aikido', minutes: 30, kcal: 0, done: false),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Confirm'), 200, scrollable: find.byType(Scrollable).first);
    await tap(tester, find.text('Confirm'));
    expect(find.text("I didn't go"), findsOneWidget);
    await tap(tester, find.text('Hard'));
    await tap(tester, find.text('Save'));

    final entry = (await services.activities.on(today)).single;
    expect((entry.done, entry.level), (true, 'Hard'));
    expect(entry.kcal, greaterThan(0));
    expect(find.text('Confirm'), findsNothing);
  });

  testWidgets('the answer to the notification removes the session or asks how it went', (tester) async {
    final notifications = Notifications();
    await start(tester, notifications: notifications);
    final today = LocalDate.fromDateTime(DateTime.now());
    for (final name in ['Aikido', 'Judo']) {
      await services.activities.save(
        ActivityEntry(date: today, activityId: name.toLowerCase(), name: name, minutes: 30, kcal: 0, done: false),
      );
    }
    final entries = await services.activities.on(today);

    notifications.answer.value = (entryId: entries.first.id, didNotGo: true);
    await tester.pumpAndSettle();
    expect((await services.activities.on(today)).single.name, 'Judo');

    notifications.answer.value = (entryId: entries.last.id, didNotGo: false);
    await tester.pumpAndSettle();
    expect(find.text("I didn't go"), findsOneWidget);
    expect(notifications.answer.value, isNull);
  });

  testWidgets('exporting an empty period says so', (tester) async {
    await start(tester);
    await tap(tester, find.text('Settings'));
    await tester.scrollUntilVisible(find.text('Export to Excel'), 300, scrollable: find.byType(Scrollable).last);
    await tap(tester, find.text('Export to Excel'));
    await tap(tester, find.text('Last 7 days'));
    expect(find.text('Nothing logged in this period.'), findsOneWidget);
  });

  testWidgets('back closes the screen, then returns to Today, then leaves the app', (tester) async {
    await start(tester);
    bool appHandlesBack() => tester
        .widgetList<PopScope<Object?>>(find.byWidgetPredicate((w) => w is PopScope))
        .any((scope) => !scope.canPop);
    expect(appHandlesBack(), isFalse);

    await tap(tester, find.text('Diary'));
    await tap(tester, find.byType(FloatingActionButton));
    await tap(tester, find.text('Food'));
    expect(find.text('Add food'), findsOneWidget);
    expect(appHandlesBack(), isTrue);

    await back(tester);
    expect(find.text('No meals on this day'), findsOneWidget);
    await back(tester);
    await expectEmptyToday(tester);
    expect(appHandlesBack(), isFalse);
  });

  testWidgets('goals are calculated, saved and shown on Today', (tester) async {
    await start(tester);
    await tester.scrollUntilVisible(find.text('Set daily goals'), 200, scrollable: find.byType(Scrollable).first);
    await tap(tester, find.text('Set daily goals'));
    await type(tester, 'Age, years', '30');
    await type(tester, 'Height, cm', '175');
    await type(tester, 'Weight, kg', '70,5');
    await tap(tester, find.text('Calculate'));
    final energy = tester.widget<TextField>(find.widgetWithText(TextField, 'Calories, kcal'));
    expect(energy.controller!.text, isNotEmpty);
    await tap(tester, find.text('Save'));

    expect(services.preferences.value.goals, isNotNull);
    expect(find.text('kcal remaining'), findsOneWidget);
    expect(find.text('Change daily goals'), findsOneWidget);
  });

  testWidgets('the theme choice applies at once', (tester) async {
    await start(tester);
    await tap(tester, find.text('Settings'));
    await tap(tester, find.text('Dark'));
    expect(services.preferences.value.theme, AppTheme.dark);
    expect(Theme.of(tester.element(find.text('Theme'))).brightness, Brightness.dark);
  });

  test('the version shown in Settings is the one in pubspec.yaml', () {
    final version = RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(appVersion, version!.group(1));
  });
}
