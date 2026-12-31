import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:caloriq/data/report.dart';
import 'package:caloriq/data/xlsx.dart';
import 'package:caloriq/domain/activity.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/goals.dart';
import 'package:caloriq/domain/meal.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final monday = LocalDate(2026, 12, 28);
  final today = monday.plusDays(1);
  Meal meal(int id, LocalDate date, MealCategory category) =>
      Meal(id: id, category: category, customName: null, date: date, time: const LocalTime(8, 0));
  FoodEntry food(int mealId, String name, NutritionFacts per100) => FoodEntry(
    id: mealId,
    foodId: null,
    mealId: mealId,
    foodName: name,
    quantity: 200,
    per100: per100,
    source: FoodSource.manual,
  );
  const full = NutritionFacts(energyKcal: 100, protein: 10, carbs: 5, fat: 2);

  test('nothing logged gives no report', () {
    expect(buildReport(meals: [], entries: [], activities: [], goals: null, today: today), isNull);
  });

  test('days, journal and average; planned sport and unknown values', () {
    final sheets = buildReport(
      meals: [meal(1, monday, MealCategory.breakfast), meal(2, today, MealCategory.lunch)],
      entries: [
        food(1, 'Iaurt <grecesc> & "miere"', full),
        food(2, 'Supă', const NutritionFacts(energyKcal: 50)),
      ],
      activities: [
        ActivityEntry(date: monday, activityId: 'aikido', name: 'Aikido', level: 'Moderate', minutes: 90, kcal: 420),
        ActivityEntry(date: today, activityId: 'judo', name: 'Judo', minutes: 30, kcal: 0, done: false),
      ],
      goals: const DailyGoals(1700, null, null, null),
      today: today,
    )!;

    final days = [for (final row in sheets[0].rows) [for (final cell in row) cell.value]];
    expect(days[1].sublist(1), [200, 1700, 20, 10, 4, 'Aikido (moderat)', 90, 420]);
    expect(days[2].sublist(1), [100, 1700, null, null, null, null, null, null]);
    // Today is unfinished, so only Monday counts.
    expect(days[3].sublist(0, 4), ['Media pe zi', 200, 1700, 20]);

    final journal = [for (final row in sheets[1].rows) [for (final cell in row) cell.value]];
    expect(journal[1].first, 'Luni, 28.12.2026');
    expect(journal[3], ['Sport', 'Aikido (moderat)', '90 min', -420]);
    expect(journal[4], ['Total mâncat', null, null, 200, 20, 10, 4]);
    expect(journal.expand((row) => row), isNot(contains('Judo')));

    final bytes = encodeXlsx(sheets);
    final files = ZipDecoder().decodeBytes(bytes);
    final sheet = utf8.decode(files.findFile('xl/worksheets/sheet2.xml')!.content);
    expect(sheet, contains('Iaurt &lt;grecesc&gt; &amp; &quot;miere&quot;'));
    final out = Platform.environment['REPORT_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
