import 'dart:io';

import 'package:caloriq/data/activity_repository.dart';
import 'package:caloriq/data/backup.dart';
import 'package:caloriq/data/database.dart';
import 'package:caloriq/data/food_log_repository.dart';
import 'package:caloriq/data/kotlin_import.dart';
import 'package:caloriq/data/preferences_repository.dart';
import 'package:caloriq/data/widget_updater.dart';
import 'package:caloriq/domain/activity.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/goals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

  ActivityEntry aikido({double kcal = 400, String level = 'Moderate'}) =>
      ActivityEntry(date: day, activityId: 'aikido', name: 'Aikido', level: level, minutes: 60, kcal: kcal);

  test('activities have unique ids and a usable usual level', () {
    expect(activities.map((a) => a.id).toSet().length, activities.length);
    for (final activity in activities) {
      expect(activity.levels, isNotEmpty);
      expect(activity.usual, lessThan(activity.levels.length), reason: activity.id);
    }
  });

  test('search knows both languages and ignores diacritics', () {
    Iterable<String> found(String query) => activities.where((a) => a.matches(query)).map((a) => a.id);
    expect(found('alergare'), contains('running'));
    expect(found('Running'), contains('running'));
    expect(found('înot'), contains('swimming'));
    expect(found('aikido'), ['aikido']);
    expect(found('arte martiale'), containsAll(['aikido', 'judo']));
  });

  test('burned calories follow effort, weight and time', () {
    expect(burnedKcal(10, 80, 30), 400);
  });

  test('entries are saved, changed, listed as recent once and deleted', () async {
    final repository = ActivityRepository(database);
    await repository.save(aikido());
    await repository.save(aikido(kcal: 500, level: 'Hard'));
    var entries = await repository.on(day);
    expect(burnedTotal(entries), 900);
    expect((await repository.recent()).single.level, 'Hard');

    final first = entries.first;
    await repository.save(
      ActivityEntry(id: first.id, date: day, activityId: null, name: 'Sparring', minutes: 10, kcal: 100),
    );
    entries = await repository.on(day);
    expect(burnedTotal(entries), 600);
    await repository.delete(first.id);
    expect((await repository.on(day)).single.kcal, 500);
  });

  test('a planned activity counts only once done', () async {
    final repository = ActivityRepository(database);
    await repository.save(
      ActivityEntry(date: day, activityId: 'aikido', name: 'Aikido', minutes: 60, kcal: 400, done: false),
    );
    final planned = (await repository.on(day)).single;
    expect(planned.done, isFalse);
    expect(burnedTotal([planned]), 0);
    await repository.save(
      ActivityEntry(id: planned.id, date: day, activityId: 'aikido', name: 'Aikido', minutes: 60, kcal: 400),
    );
    expect(burnedTotal(await repository.on(day)), 400);
  });

  test('activities logged before planning existed are done', () async {
    final temp = await Directory.systemTemp.createTemp('caloriq_test');
    addTearDown(() => temp.delete(recursive: true));
    final path = '${temp.path}/v8.db';
    final old = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE activity_entries (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, date TEXT NOT NULL, '
            'activity TEXT, name TEXT NOT NULL, level TEXT NOT NULL, minutes INTEGER NOT NULL, kcal REAL NOT NULL)',
          );
          await db.insert('activity_entries', {'date': '$day', 'name': 'Walk', 'level': '', 'minutes': 30, 'kcal': 90});
        },
      ),
    );
    await old.close();
    final upgraded = await CaloriqDatabase.open(path);
    addTearDown(upgraded.close);
    expect((await ActivityRepository(upgraded).on(day)).single.done, isTrue);
  });

  test('a plan lands on its weekdays or every few days', () {
    ActivityPlan plan({Set<int> weekdays = const {}, int every = 0}) => ActivityPlan(
      activityId: 'aikido',
      name: 'Aikido',
      weekdays: weekdays,
      every: every,
      start: day, // a Tuesday
      askAt: const LocalTime(20, 30),
    );
    expect(plan(weekdays: {2, 4}).dates(day, day.plusDays(7)), [day, day.plusDays(2), day.plusDays(7)]);
    expect(plan(every: 3).dates(day.plusDays(1), day.plusDays(7)), [day.plusDays(3), day.plusDays(6)]);
  });

  test('a repeated activity fills the coming weeks once and can be stopped', () async {
    final repository = ActivityRepository(database);
    await repository.addPlan(
      ActivityPlan(activityId: 'aikido', name: 'Aikido', every: 7, start: day, askAt: const LocalTime(20, 30)),
      day,
    );
    var planned = await repository.planned(day);
    expect(planned.length, ActivityRepository.planHorizonDays ~/ 7 + 1);
    expect((planned.first.done, planned.first.askAt), (false, const LocalTime(20, 30)));
    expect(await repository.recent(), isEmpty);

    // A skipped day does not come back.
    await repository.delete(planned.first.id);
    await repository.extendPlans(day);
    expect((await repository.on(day)), isEmpty);
    await repository.extendPlans(day.plusDays(7));
    expect((await repository.planned(day)).length, planned.length);

    await repository.deleteFrom((await repository.planned(day))[1]);
    expect((await repository.planned(day)).length, 1);
    await repository.extendPlans(day.plusDays(70));
    expect((await repository.planned(day)).length, 1);
  });

  test('a backup carries the activities and the setting', () async {
    final preferences = await PreferencesRepository.load();
    await preferences.setAddBurned(true);
    await ActivityRepository(database).save(aikido());
    final bytes = await createBackup(database, preferences.export());

    final temp = await Directory.systemTemp.createTemp('caloriq_test');
    addTearDown(() => temp.delete(recursive: true));
    final file = File('${temp.path}/backup.db')..writeAsBytesSync(bytes);
    final target = await CaloriqDatabase.open(inMemoryDatabasePath);
    addTearDown(target.close);
    final result = await importKotlinDatabase(target, file.path, replace: true);
    expect((await ActivityRepository(target).on(day)).single.name, 'Aikido');
    expect(result.settings['add_burned'], 'true');
  });

  test('the widget adds burned calories only when asked to', () async {
    final preferences = await PreferencesRepository.load();
    await preferences.setGoals(const DailyGoals(2000, null, null, null));
    await ActivityRepository(database).save(aikido());
    final widget = WidgetUpdater(database, FoodLogRepository(database), preferences);
    expect((await widget.figures(day))['goal'], 2000);
    await preferences.setAddBurned(true);
    expect((await widget.figures(day))['goal'], 2400);
  });
}
