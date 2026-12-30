import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/food.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import '../domain/saved_meal.dart';
import 'app_scope.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

/// Adds several foods at once to meal [mealId]: the last meal of the same kind, or a saved meal.
class QuickAdd extends StatefulWidget {
  const QuickAdd({super.key, required this.mealId});

  final int mealId;

  @override
  State<QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<QuickAdd> {
  late final _log = AppScope.of(context).log;
  late final Stream<List<SavedMeal>> _saved = _log.watchSavedMeals();
  late Future<({Meal meal, List<FoodEntry> entries})?> _previous = _log.previousMeal(widget.mealId);
  var _adding = false;

  @override
  void didUpdateWidget(QuickAdd old) {
    super.didUpdateWidget(old);
    if (old.mealId != widget.mealId) _previous = _log.previousMeal(widget.mealId);
  }

  Future<void> _add(List<FoodEntry> entries) async {
    if (_adding) return;
    _adding = true;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await _log.addPortions(entries, widget.mealId);
    navigator.popUntil((route) => route.isFirst);
    messenger.showSnackBar(SnackBar(content: Text(entries.length == 1 ? '1 food added' : '${entries.length} foods added')));
  }

  Future<void> _delete(SavedMeal meal) async {
    if (await confirmDelete(context, 'Delete saved meal?', '"${meal.name}" will be removed. Your diary is not changed.')) {
      await _log.deleteSavedMeal(meal.id);
    }
  }

  String _summary(List<FoodEntry> entries) {
    final kcal = NutritionTotals.of([for (final e in entries) e.nutrition]).energyKcal;
    return '${formatTotal(kcal, formatKcal)} · ${entries.map((e) => e.foodName).join(', ')}';
  }

  Widget _tile({required IconData icon, required String title, required List<FoodEntry> entries, Widget? trailing}) =>
      Card(
        color: context.colors.surfaceContainerLow,
        margin: const EdgeInsets.only(bottom: Spacing.xs),
        child: ListTile(
          leading: Icon(icon, color: context.colors.primary),
          title: Text(title),
          subtitle: Text(_summary(entries), maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: trailing,
          onTap: () => _add(entries),
        ),
      );

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _saved,
    builder: (context, saved) => FutureBuilder(
      future: _previous,
      builder: (context, previous) {
        final last = previous.data;
        final meals = saved.data ?? const <SavedMeal>[];
        if (last == null && meals.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader('Quick add'),
            if (last != null) _tile(icon: Icons.history, title: _repeatTitle(last.meal), entries: last.entries),
            for (final meal in meals)
              _tile(
                icon: Icons.bookmark_outline,
                title: meal.name,
                entries: meal.entries,
                trailing: IconButton(
                  onPressed: () => _delete(meal),
                  tooltip: 'Delete saved meal',
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          ],
        );
      },
    ),
  );

  String _repeatTitle(Meal meal) {
    final label = categoryLabel(meal.category).toLowerCase();
    final yesterday = LocalDate.fromDateTime(DateTime.now()).plusDays(-1);
    return meal.date == yesterday
        ? "Repeat yesterday's $label"
        : 'Repeat $label from ${formatDate(context, meal.date)}';
  }
}
