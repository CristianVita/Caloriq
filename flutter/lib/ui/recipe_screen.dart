import 'package:flutter/material.dart';

import '../domain/nutrition.dart';
import '../domain/recipe.dart';
import 'app_scope.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

/// Creates a recipe, or edits [recipe].
class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key, this.recipe});

  final Recipe? recipe;

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  late final _name = TextEditingController(text: widget.recipe?.name ?? '');
  late final _portions = TextEditingController(text: '${widget.recipe?.portions ?? 4}');
  late final _ingredients = [...?widget.recipe?.ingredients];
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _portions.dispose();
    super.dispose();
  }

  Recipe? get _draft {
    final portions = int.tryParse(_portions.text.trim());
    if (portions == null || portions < 1 || _ingredients.isEmpty) return null;
    return Recipe(id: 0, name: _name.text.trim(), portions: portions, ingredients: _ingredients);
  }

  Future<void> _addIngredient() async {
    final ingredient = await Navigator.push(
      context,
      MaterialPageRoute<Ingredient>(builder: (_) => const IngredientScreen()),
    );
    if (ingredient != null && mounted) {
      setState(() {
        _ingredients.add(ingredient);
        _problem = null;
      });
    }
  }

  Future<void> _save() async {
    final draft = _draft;
    final problem = _name.text.trim().isEmpty
        ? 'Give the recipe a name.'
        : _ingredients.isEmpty
        ? 'Add at least one ingredient.'
        : draft == null
        ? 'Portions must be a whole number above 0.'
        : null;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final navigator = Navigator.of(context);
    await AppScope.of(context).recipes.save(
      id: widget.recipe?.id,
      name: draft!.name,
      portions: draft.portions,
      ingredients: draft.ingredients,
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return SubScreen(
      title: widget.recipe == null ? 'New recipe' : 'Edit recipe',
      children: [
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Recipe name'),
        ),
        const SectionHeader('Ingredients'),
        for (final (index, ingredient) in _ingredients.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(ingredient.name),
            subtitle: Text(
              '${formatAmount(context, ingredient.quantity, ingredient.unit)} · '
              '${formatKcal(ingredient.nutrition.energyKcal)}',
            ),
            trailing: IconButton(
              tooltip: 'Remove ingredient',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _ingredients.removeAt(index)),
            ),
          ),
        OutlinedButton.icon(onPressed: _addIngredient, icon: const Icon(Icons.add), label: const Text('Add ingredient')),
        TextField(
          controller: _portions,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() => _problem = null),
          decoration: const InputDecoration(labelText: 'Portions'),
        ),
        if (draft != null)
          Text(
            '${formatKcal(draft.perPortion.energyKcal)} per portion',
            style: context.text.titleMedium,
            textAlign: TextAlign.center,
          ),
        if (_problem != null) Text(_problem!, style: context.text.bodyMedium?.copyWith(color: context.colors.error)),
        FilledButton(onPressed: _save, child: const Text('Save recipe')),
      ],
    );
  }
}

/// Picks one ingredient among the saved and the basic foods, with its amount. Works offline.
class IngredientScreen extends StatefulWidget {
  const IngredientScreen({super.key});

  @override
  State<IngredientScreen> createState() => _IngredientScreenState();
}

typedef _Choice = ({String name, NutritionFacts per100, MeasureUnit unit});

class _IngredientScreenState extends State<IngredientScreen> {
  var _choices = const <_Choice>[];
  var _run = 0;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String text) async {
    final catalog = AppScope.of(context).catalog;
    final run = ++_run;
    final saved = await catalog.searchLocal(text);
    final savedIds = {for (final food in saved) ?food.externalId};
    final basic = await catalog.searchGeneric(text);
    if (!mounted || run != _run) return;
    setState(() {
      _choices = [
        for (final f in saved) (name: f.name, per100: f.per100, unit: f.nutritionUnit ?? MeasureUnit.gram),
        for (final f in basic)
          if (!savedIds.contains(f.id)) (name: f.nameRo, per100: f.per100, unit: MeasureUnit.gram),
      ];
    });
  }

  Future<void> _pick(_Choice choice) async {
    final navigator = Navigator.of(context);
    final quantity = await askNumber(context, title: choice.name, label: 'Amount, ${unitSymbol(choice.unit)}');
    if (quantity != null) {
      navigator.pop(Ingredient(name: choice.name, per100: choice.per100, quantity: quantity, unit: choice.unit));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add ingredient')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.screen, vertical: Spacing.sm),
            child: TextField(
              onChanged: _search,
              decoration: const InputDecoration(labelText: 'Saved or basic food', prefixIcon: Icon(Icons.search)),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
              itemCount: _choices.length,
              itemBuilder: (_, index) {
                final choice = _choices[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(choice.name),
                  subtitle: Text('${formatKcal(choice.per100.energyKcal)} per 100 ${unitSymbol(choice.unit)}'),
                  onTap: () => _pick(choice),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
