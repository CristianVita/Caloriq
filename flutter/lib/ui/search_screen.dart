import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/food.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import '../network/food_database_api.dart';
import '../network/search_text.dart';
import 'app_scope.dart';
import 'entry_screen.dart';
import 'estimate_screen.dart';
import 'format.dart';
import 'quick_add.dart';
import 'scan_screen.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Phase { idle, loading, done, failed }

/// Find a food (saved, basic or online) to add to meal [mealId].
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.mealId});

  final int mealId;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _debounce = Duration(milliseconds: 700);
  static const _minOnlineQuery = 3;

  /// Opened with "+", the meal is only suggested by the time of day and can be changed here.
  late var _mealId = widget.mealId;

  final _query = TextEditingController();
  Timer? _timer;
  var _localRun = 0;
  var _onlineRun = 0;

  var _saved = const <Food>[];
  var _basic = const <GenericFood>[];
  var _online = const <RemoteProduct>[];
  var _phase = _Phase.idle;
  FoodLookupException? _failure;
  var _tooShort = false;
  var _lastOnline = '';

  @override
  void initState() {
    super.initState();
    _searchLocal();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    _searchLocal();
    _timer?.cancel();
    // Online search waits for a pause in typing.
    _timer = Timer(_debounce, () {
      if (_query.text != _lastOnline) _searchOnline();
    });
  }

  /// Saved foods answer instantly and work offline.
  Future<void> _searchLocal() async {
    final catalog = AppScope.of(context).catalog;
    final run = ++_localRun;
    final text = _query.text;
    final saved = await catalog.searchLocal(text);
    // A basic food already saved is listed once, under the saved ones.
    final savedIds = {for (final food in saved) ?food.externalId};
    final basic = [
      for (final food in await catalog.searchGeneric(text))
        if (!savedIds.contains(food.id)) food,
    ];
    if (mounted && run == _localRun) {
      setState(() {
        _saved = saved;
        _basic = basic;
      });
    }
  }

  Future<void> _searchOnline() async {
    final catalog = AppScope.of(context).catalog;
    final run = ++_onlineRun;
    final text = _lastOnline = _query.text;
    final trimmed = text.trim();
    if (!SearchText.isBarcode(trimmed) && SearchText.normalize(trimmed).length < _minOnlineQuery) {
      setState(() {
        _online = const [];
        _phase = _Phase.idle;
        _failure = null;
        _tooShort = trimmed.isNotEmpty;
      });
      return;
    }
    setState(() {
      _phase = _Phase.loading;
      _failure = null;
      _tooShort = false;
    });
    try {
      final products = await catalog.searchOnline(trimmed);
      if (!mounted || run != _onlineRun) return;
      final savedBarcodes = {for (final food in _saved) ?food.barcode};
      setState(() {
        _online = [
          for (final product in products)
            if (!savedBarcodes.contains(product.barcode)) product,
        ];
        _phase = _Phase.done;
      });
    } on FoodLookupException catch (failure) {
      if (!mounted || run != _onlineRun) return;
      setState(() {
        _online = const [];
        _phase = _Phase.failed;
        _failure = failure;
      });
    }
  }

  void _open(Widget screen) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final pending = PendingMeal.fromMealId(_mealId);
    final muted = context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);
    final rows = <Widget>[
      if (pending != null) _mealPicker(pending),
      TextField(
        controller: _query,
        onChanged: (_) => _changed(),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: 'Name, brand or barcode',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _query.clear();
                    _changed();
                  },
                  tooltip: 'Clear',
                  icon: const Icon(Icons.clear),
                ),
        ),
      ),
      Row(
        children: [
          _option(Icons.qr_code_scanner, 'Scan', () => _open(ScanScreen(mealId: _mealId))),
          _option(Icons.chat_bubble_outline, 'Describe', () => _open(EstimateScreen(mealId: _mealId, fromText: true))),
          _option(Icons.photo_camera_outlined, 'Photo', () => _open(EstimateScreen(mealId: _mealId))),
          _option(Icons.edit_outlined, 'Manual', () => _open(EntryScreen(mealId: _mealId))),
        ],
      ),
      if (_query.text.trim().isEmpty) QuickAdd(mealId: _mealId),
      if (_saved.isNotEmpty) ...[
        SectionHeader(_query.text.trim().isEmpty ? 'Recent foods' : 'Saved foods'),
        for (final food in _saved)
          _result(
            name: food.name,
            brand: food.brand,
            imageUrl: food.imageUrl,
            per100: food.per100,
            unit: food.nutritionUnit,
            onTap: () => _open(EntryScreen(mealId: _mealId, foodId: food.id)),
          ),
      ],
      if (_basic.isNotEmpty) ...[
        const SectionHeader('Basic foods (USDA)'),
        for (final food in _basic)
          _result(
            name: food.nameRo,
            brand: food.nameEn,
            per100: food.per100,
            unit: MeasureUnit.gram,
            onTap: () => _open(EntryScreen(mealId: _mealId, genericId: food.id)),
          ),
      ],
      const SectionHeader('Open Food Facts'),
      if (_phase == _Phase.loading)
        Row(
          spacing: Spacing.sm,
          children: [
            const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3)),
            Text('Searching online…', style: context.text.bodyMedium),
          ],
        )
      else if (_phase == _Phase.failed)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(lookupMessage(_failure), style: context.text.bodyMedium?.copyWith(color: context.colors.error)),
            TextButton(onPressed: _searchOnline, child: const Text('Try again')),
          ],
        )
      else if (_tooShort)
        Text('Type at least 3 characters to search online.', style: muted)
      else if (_phase == _Phase.idle)
        Text('Type at least 3 characters or a barcode to search online. Saved foods work offline.', style: muted)
      else if (_online.isEmpty)
        Text('No online results. You can create the food manually.', style: muted),
      for (final product in _online)
        _result(
          name: product.name,
          brand: product.brand,
          imageUrl: product.imageUrl,
          per100: product.per100,
          unit: product.nutritionUnit,
          onTap: () => _open(EntryScreen(mealId: _mealId, barcode: product.barcode)),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: Text(
          'Product data and photos from Open Food Facts (openfoodfacts.org), available under the ODbL licence; '
          'photos under CC BY-SA. Data may be incomplete or wrong, so check it against the package.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Add food')),
      body: SafeArea(
        top: false,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.screen, vertical: Spacing.sm),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: Spacing.xs),
          itemBuilder: (_, index) => rows[index],
        ),
      ),
    );
  }

  Widget _option(IconData icon, String label, VoidCallback onTap) => Expanded(
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: Spacing.xs)),
      child: Column(children: [Icon(icon), Text(label, maxLines: 1)]),
    ),
  );

  Widget _mealPicker(PendingMeal meal) => Align(
    alignment: Alignment.centerLeft,
    child: PopupMenuButton<MealCategory>(
      onSelected: (category) => setState(() => _mealId = PendingMeal(category, meal.date).toMealId()),
      itemBuilder: (_) => [
        for (final category in MealCategory.values)
          PopupMenuItem(value: category, child: Text(categoryLabel(category))),
      ],
      child: Padding(
        padding: const EdgeInsets.all(Spacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${categoryLabel(meal.category)} · ${formatDayLabel(context, meal.date)}',
              style: context.text.labelLarge?.copyWith(color: context.colors.primary),
            ),
            Icon(Icons.arrow_drop_down, color: context.colors.primary),
          ],
        ),
      ),
    ),
  );

  Widget _result({
    required String name,
    String? brand,
    String? imageUrl,
    required NutritionFacts per100,
    required MeasureUnit? unit,
    required VoidCallback onTap,
  }) {
    final basis = switch (unit) {
      MeasureUnit.gram => 'g',
      MeasureUnit.milliliter => 'ml',
      null => 'g or ml',
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
        child: Row(
          spacing: Spacing.md,
          children: [
            RemoteImage(imageUrl, key: ValueKey(imageUrl)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (brand != null)
                    Text(
                      brand,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  Text(
                    '${formatKcal(per100.energyKcal)} per 100 $basis',
                    style: context.text.labelMedium?.copyWith(color: context.colors.primary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
