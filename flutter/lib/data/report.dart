import '../domain/activity.dart';
import '../domain/dates.dart';
import '../domain/food.dart';
import '../domain/goals.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import 'xlsx.dart';

/// The meals and sport between two days as a spreadsheet, meant to be read by
/// someone else (a nutritionist), so its texts are Romanian. Returns null when
/// there is nothing to show. Only activities marked as done are counted.
List<Sheet>? buildReport({
  required List<Meal> meals,
  required List<FoodEntry> entries,
  required List<ActivityEntry> activities,
  required DailyGoals? goals,
  required LocalDate today,
}) {
  final done = activities.where((a) => a.done).toList();
  final sections = mealSections(meals, entries).where((s) => s.entries.isNotEmpty).toList();
  final dates = {for (final s in sections) s.meal.date, for (final a in done) a.date}.toList()..sort();
  if (dates.isEmpty) return null;

  final days = <List<Cell>>[
    _header([
      'Data',
      'Calorii (kcal)',
      if (goals != null) 'Obiectiv actual (kcal)',
      'Proteine (g)',
      'Carbohidrați (g)',
      'Grăsimi (g)',
      'Activitate fizică',
      'Durată (min)',
      'Calorii arse (kcal)',
    ]),
  ];
  final journal = <List<Cell>>[
    _header([
      'Masă / Activitate',
      'Aliment',
      'Cantitate',
      'Calorii (kcal)',
      'Proteine (g)',
      'Carbohidrați (g)',
      'Grăsimi (g)',
    ]),
  ];
  // Days that count for the average: those with food, without the unfinished one.
  final complete = <NutritionTotals>[];
  var incomplete = false;

  for (final date in dates) {
    final ofDay = sections.where((s) => s.meal.date == date).toList();
    final sport = done.where((a) => a.date == date).toList();
    final totals = NutritionTotals.of([
      for (final section in ofDay)
        for (final entry in section.entries) entry.nutrition,
    ]);
    final macros = [totals.energyKcal, totals.protein, totals.carbs, totals.fat];
    if (ofDay.isNotEmpty) {
      incomplete = incomplete || macros.any((m) => !m.isComplete);
      if (date != today) complete.add(totals);
    }
    // A day with sport only has unknown food, not zero calories.
    Cell sum(NutrientTotal total, {bool bold = false}) => (
      value: ofDay.isEmpty ? null : total.value,
      style: total.isComplete
          ? (bold ? CellStyle.totalNumber : CellStyle.number)
          : (bold ? CellStyle.totalAtLeast : CellStyle.atLeast),
    );

    days.add([
      (value: _serial(date), style: CellStyle.date),
      sum(totals.energyKcal),
      if (goals != null) _number(goals.energyKcal),
      sum(totals.protein),
      sum(totals.carbs),
      sum(totals.fat),
      _text(sport.map(_activityName).join(', ')),
      _number(sport.isEmpty ? null : sport.fold<int>(0, (total, a) => total + a.minutes)),
      _number(sport.isEmpty ? null : burnedTotal(sport)),
    ]);

    journal.add([
      (value: '${_weekdays[date.weekday - 1]}, ${_written(date)}', style: CellStyle.dayTitle),
      for (var i = 0; i < 6; i++) (value: null, style: CellStyle.dayTitle),
    ]);
    for (final section in ofDay) {
      for (final entry in section.entries) {
        final n = entry.nutrition;
        journal.add([
          _text(_mealName(section.meal)),
          _text(entry.foodBrand == null ? entry.foodName : '${entry.foodName} (${entry.foodBrand})'),
          _text('${_amount(entry.quantity)} ${entry.quantityUnit == MeasureUnit.gram ? 'g' : 'ml'}'),
          _number(n.energyKcal),
          _number(n.protein),
          _number(n.carbs),
          _number(n.fat),
        ]);
      }
    }
    for (final activity in sport) {
      journal.add([
        _text('Sport'),
        _text(_activityName(activity)),
        _text('${activity.minutes} min'),
        // Negative: burned, not eaten.
        _number(-activity.kcal.round()),
      ]);
    }
    if (ofDay.isNotEmpty) {
      journal.add([
        (value: 'Total mâncat', style: CellStyle.total),
        (value: null, style: CellStyle.total),
        (value: null, style: CellStyle.total),
        for (final total in macros) sum(total, bold: true),
      ]);
    }
    journal.add([]);
  }

  if (complete.isNotEmpty) {
    Cell average(NutrientTotal Function(NutritionTotals) of) {
      final values = complete.map((t) => of(t).value).nonNulls.toList();
      final exact = complete.every((t) => of(t).isComplete);
      return (
        value: values.isEmpty ? null : values.fold<double>(0, (a, b) => a + b) / values.length,
        style: exact ? CellStyle.totalNumber : CellStyle.totalAtLeast,
      );
    }

    days.add([
      (value: 'Media pe zi', style: CellStyle.total),
      average((t) => t.energyKcal),
      if (goals != null) (value: goals.energyKcal, style: CellStyle.totalNumber),
      average((t) => t.protein),
      average((t) => t.carbs),
      average((t) => t.fat),
      for (var i = 0; i < 3; i++) (value: null, style: CellStyle.total),
    ]);
  }
  final notes = [
    if (complete.isNotEmpty) 'Media: zilele cu mâncare notată, fără ziua de azi.',
    if (incomplete) '≥ înseamnă cel puțin atât: la un aliment valoarea nu este cunoscută.',
    'Caloriile arse sunt estimări.',
  ];
  days.add([]);
  days.addAll([
    for (final note in notes) [(value: note, style: CellStyle.note)],
  ]);

  return [
    (name: 'Zile', widths: [14, 14, if (goals != null) 14, 13, 16, 12, 28, 12, 14], rows: days),
    (name: 'Jurnal', widths: [20, 44, 13, 14, 13, 16, 12], rows: journal),
  ];
}

List<Cell> _header(List<String> titles) => [for (final title in titles) (value: title, style: CellStyle.header)];

Cell _text(String text) => (value: text.isEmpty ? null : text, style: CellStyle.plain);

Cell _number(num? value) => (value: value, style: CellStyle.number);

/// The day as spreadsheets count it, from 30 December 1899.
int _serial(LocalDate date) => date.epochDay + 25569;

String _written(LocalDate date) =>
    '${'${date.day}'.padLeft(2, '0')}.${'${date.month}'.padLeft(2, '0')}.${date.year}';

const _weekdays = ['Luni', 'Marți', 'Miercuri', 'Joi', 'Vineri', 'Sâmbătă', 'Duminică'];

String _amount(double quantity) =>
    quantity == quantity.roundToDouble() ? '${quantity.round()}' : quantity.toStringAsFixed(1).replaceAll('.', ',');

String _mealName(Meal meal) =>
    meal.customName ??
    switch (meal.category) {
      MealCategory.breakfast => 'Mic dejun',
      MealCategory.lunch => 'Prânz',
      MealCategory.dinner => 'Cină',
      MealCategory.snack => 'Gustare',
      MealCategory.other => 'Altă masă',
    };

/// The activity keeps the name it was logged with; its intensity is translated.
String _activityName(ActivityEntry entry) {
  final level = switch (entry.level) {
    'Light' => 'ușor',
    'Moderate' => 'moderat',
    'Hard' => 'intens',
    final other => double.tryParse(other) != null ? '$other km/h' : other,
  };
  return level.isEmpty ? entry.name : '${entry.name} ($level)';
}
