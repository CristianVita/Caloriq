import 'dates.dart';
import 'food.dart';
import 'meal.dart';
import 'nutrition.dart';

/// Calories per day, for the days with at least one food logged.
Map<LocalDate, NutrientTotal> dailyEnergy(List<Meal> meals, List<FoodEntry> entries) {
  final dates = {for (final m in meals) m.id: m.date};
  final perDay = <LocalDate, List<NutritionFacts>>{};
  for (final e in entries) {
    final date = dates[e.mealId];
    if (date != null) (perDay[date] ??= []).add(e.nutrition);
  }
  return {for (final MapEntry(:key, :value) in perDay.entries) key: NutritionTotals.of(value).energyKcal};
}

class CalorieStats {
  const CalorieStats({required this.average, required this.days, required this.withinGoal, required this.isComplete});

  /// Kcal per logged day; null if no day has a known value.
  final double? average;

  /// Days with known calories.
  final int days;

  /// How many of them did not exceed the goal; null without a goal.
  final int? withinGoal;

  /// False when some food's calories are unknown, so [average] is a lower bound.
  final bool isComplete;
}

/// The [length] days before [today]; today is left out because it is not over.
CalorieStats calorieStats(Map<LocalDate, NutrientTotal> daily, LocalDate today, int length, int? goal) {
  final values = <double>[];
  var complete = true;
  for (var i = 1; i <= length; i++) {
    final total = daily[today.plusDays(-i)];
    final value = total?.value;
    if (value == null) continue;
    values.add(value);
    complete = complete && total!.isComplete;
  }
  return CalorieStats(
    average: values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length,
    days: values.length,
    withinGoal: goal == null ? null : values.where((v) => v.round() <= goal).length,
    isComplete: complete,
  );
}
