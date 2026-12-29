import 'dates.dart';
import 'food.dart';
import 'nutrition.dart';

/// Default meal categories. Stored by [dbName], so never change one.
enum MealCategory {
  breakfast('BREAKFAST'),
  lunch('LUNCH'),
  dinner('DINNER'),
  snack('SNACK'),
  other('OTHER');

  const MealCategory(this.dbName);

  final String dbName;

  static MealCategory fromDb(String text) => values.firstWhere((v) => v.dbName == text);
}

/// A meal logged on a specific date and time, holding its own list of foods.
/// A day can have any number of meals. [customName] overrides the category label when set.
class Meal {
  const Meal({
    required this.id,
    required this.category,
    required this.customName,
    required this.date,
    required this.time,
  });

  final int id;
  final MealCategory category;
  final String? customName;
  final LocalDate date;
  final LocalTime time;
}

/// What the user entered to create or update a meal.
class MealDraft {
  const MealDraft({required this.category, required this.customName, required this.date, required this.time});

  final MealCategory category;
  final String? customName;
  final LocalDate date;
  final LocalTime time;
}

/// Where a moved or copied food goes: a meal that exists, or one to be created first.
sealed class MealTarget {
  const MealTarget();
}

class ExistingMeal extends MealTarget {
  const ExistingMeal(this.mealId);

  final int mealId;
}

class NewMeal extends MealTarget {
  const NewMeal(this.draft);

  final MealDraft draft;
}

/// "The [category] meal of [date]", which may not exist yet. It travels as a negative meal id, so
/// the add-food screens need no second argument and no empty meal is created if the user
/// backs out. The repository finds or creates the meal when the first food is saved.
class PendingMeal {
  const PendingMeal(this.category, this.date);

  final MealCategory category;
  final LocalDate date;

  static const _slots = 10;

  /// Keeps ids negative for dates before 1970 too.
  static const _dayOffset = 1000000;

  int toMealId() => -((date.epochDay + _dayOffset) * _slots + category.index + 1);

  static PendingMeal? fromMealId(int mealId) {
    if (mealId >= 0) return null;
    final value = -mealId - 1;
    final slot = value % _slots;
    if (slot >= MealCategory.values.length) return null;
    return PendingMeal(MealCategory.values[slot], LocalDate.ofEpochDay(value ~/ _slots - _dayOffset));
  }

  /// The meal usually eaten at [time].
  static MealCategory categoryAt(LocalTime time) => switch (time.hour) {
    >= 4 && <= 10 => MealCategory.breakfast,
    >= 11 && <= 15 => MealCategory.lunch,
    >= 18 && <= 22 => MealCategory.dinner,
    _ => MealCategory.snack,
  };

  @override
  bool operator ==(Object other) => other is PendingMeal && other.category == category && other.date == date;

  @override
  int get hashCode => Object.hash(category, date);
}

class MealSection {
  const MealSection(this.meal, this.entries, this.totals);

  final Meal meal;
  final List<FoodEntry> entries;
  final NutritionTotals totals;
}

/// One section per meal in the given (chronological) order; meals without foods are kept.
List<MealSection> mealSections(List<Meal> meals, List<FoodEntry> entries) => [
  for (final meal in meals) _section(meal, entries.where((e) => e.mealId == meal.id).toList()),
];

MealSection _section(Meal meal, List<FoodEntry> entries) =>
    MealSection(meal, entries, NutritionTotals.of([for (final e in entries) e.nutrition]));
