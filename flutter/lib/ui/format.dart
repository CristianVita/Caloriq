import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../domain/dates.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import '../network/food_database_api.dart';

/// Display formatting. Unknown values are shown as "—", never as 0.
const unknownValue = '—';

String kcalNumber(double value) => value.round().toString();

/// At most one decimal, with the decimal mark of the device language.
String gramsNumber(BuildContext context, double value) =>
    NumberFormat('0.#', Localizations.localeOf(context).toLanguageTag()).format(value);

String formatKcal(double? value) => value == null ? unknownValue : '${kcalNumber(value)} kcal';

String formatGrams(BuildContext context, double? value) =>
    value == null ? unknownValue : '${gramsNumber(context, value)} g';

/// A total; prefixed with "≥" when some items had an unknown value.
String formatTotal(NutrientTotal total, String Function(double?) format) {
  final text = format(total.value);
  return total.value != null && !total.isComplete ? '≥ $text' : text;
}

String unitSymbol(MeasureUnit unit) => unit == MeasureUnit.gram ? 'g' : 'ml';

/// An amount with its unit ("200 g", "250 ml").
String formatAmount(BuildContext context, double value, MeasureUnit unit) =>
    '${gramsNumber(context, value)} ${unitSymbol(unit)}';

String formatDate(BuildContext context, LocalDate date) =>
    DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(date.atTime(const LocalTime(12, 0)));

String formatDayLabel(BuildContext context, LocalDate date) {
  final today = LocalDate.fromDateTime(DateTime.now());
  if (date == today) return 'Today';
  if (date == today.plusDays(-1)) return 'Yesterday';
  if (date == today.plusDays(1)) return 'Tomorrow';
  return formatDate(context, date);
}

String formatTime(BuildContext context, LocalTime time) =>
    TimeOfDay(hour: time.hour, minute: time.minute).format(context);

String categoryLabel(MealCategory category) => switch (category) {
  MealCategory.breakfast => 'Breakfast',
  MealCategory.lunch => 'Lunch',
  MealCategory.dinner => 'Dinner',
  MealCategory.snack => 'Snack',
  MealCategory.other => 'Other',
};

/// The custom name if the user set one, otherwise the category label.
String mealLabel(Meal meal) => meal.customName ?? categoryLabel(meal.category);

/// Why an online lookup did not produce a result.
String lookupMessage(FoodLookupException? failure) => switch (failure) {
  null => 'Product not found.',
  NoConnection() => 'No internet connection. Saved foods are still available.',
  RateLimited() => 'Too many searches. Wait a minute and try again.',
  ServerError() || BadResponse() => 'Open Food Facts is not responding right now. Try again later.',
};
