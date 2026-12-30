import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/food.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import '../domain/recipe.dart';
import '../domain/saved_meal.dart';
import 'app_scope.dart';
import 'format.dart';
import 'recipe_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Adds to meal [mealId] in one go: the last meal of the same kind, a saved meal, or portions of a recipe.
class QuickAdd extends StatefulWidget {
  const QuickAdd({super.key, required this.mealId});

  final int mealId;

  @override
  State<QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<QuickAdd> {
  late final _log = AppScope.of(context).log;
  late final Stream<List<SavedMeal>> _saved = _log.watchSavedMeals();
  late final Stream<List<Recipe>> _recipes = AppScope.of(context).recipes.watch();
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

  Future<void> _addRecipe(Recipe recipe) async {
    final count = await askNumber(context, title: recipe.name, label: 'Portions', initial: '1');
    if (count != null && mounted) await _add([recipe.entry(count)]);
  }

  void _editRecipe([Recipe? recipe]) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RecipeScreen(recipe: recipe)));

  Future<void> _deleteRecipe(Recipe recipe) async {
    final recipes = AppScope.of(context).recipes;
    if (await confirmDelete(context, 'Delete recipe?', '"${recipe.name}" will be removed. Your diary is not changed.')) {
      await recipes.delete(recipe.id);
    }
  }

  Widget _recipeTile(Recipe recipe) => Card(
    color: context.colors.surfaceContainerLow,
    margin: const EdgeInsets.only(bottom: Spacing.xs),
    child: ListTile(
      leading: Icon(Icons.soup_kitchen_outlined, color: context.colors.primary),
      title: Text(recipe.name),
      subtitle: Text('${formatKcal(recipe.perPortion.energyKcal)} per portion'),
      trailing: PopupMenuButton<bool>(
        tooltip: 'Recipe options',
        onSelected: (edit) => edit ? _editRecipe(recipe) : _deleteRecipe(recipe),
        itemBuilder: (_) => const [
          PopupMenuItem(value: true, child: Text('Edit')),
          PopupMenuItem(value: false, child: Text('Delete')),
        ],
      ),
      onTap: () => _addRecipe(recipe),
    ),
  );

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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (last != null || meals.isNotEmpty) const SectionHeader('Quick add'),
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
            const SectionHeader('Recipes'),
            StreamBuilder(
              stream: _recipes,
              builder: (context, recipes) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final recipe in recipes.data ?? const <Recipe>[]) _recipeTile(recipe)],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(onPressed: _editRecipe, icon: const Icon(Icons.add), label: const Text('New recipe')),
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
