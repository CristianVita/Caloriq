import 'package:flutter/material.dart' hide FormField;
import 'package:flutter/services.dart';

import '../domain/entry_form.dart';
import '../domain/food.dart';
import '../domain/nutrition.dart';
import '../network/food_database_api.dart';
import 'app_scope.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

/// Origin details of an entry that does not come from a hand-typed food.
typedef _Product = ({String? brand, String? imageUrl, FoodSource source, bool isCorrected});

/// Approximate values, offered as a starting point.
const _typicalDensities = [('Water, juice 1.0', 1.0), ('Milk 1.03', 1.03), ('Oil 0.92', 0.92), ('Honey 1.42', 1.42)];

/// Must be filled for a food typed by hand, as checked by `validate(requireCore: true)`.
const _coreFields = {FormField.energy, FormField.fat, FormField.carbs, FormField.protein};

final _numberInput = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

String _errorText(FieldError error) => switch (error) {
  FieldError.required => 'Required',
  FieldError.invalidNumber => 'Enter a valid number',
  FieldError.outOfRange => 'Value out of range',
  FieldError.densityNeeded => 'Enter the density to convert',
  FieldError.macrosExceed100 => 'Protein, carbs and fat add up to more than 100 g or 100 ml can contain',
};

/// Add a food to meal [mealId], or edit the entry [entryId]. A new entry starts
/// from a saved food ([foodId]), an online product that is not saved yet
/// ([barcode]), a basic food ([genericId]) or from nothing: a manual food, which
/// keeps the scanned code [newBarcode] so it is recognised next time.
class EntryScreen extends StatefulWidget {
  const EntryScreen({super.key, this.entryId, this.mealId, this.foodId, this.barcode, this.genericId, this.newBarcode});

  final int? entryId;
  final int? mealId;
  final int? foodId;
  final String? barcode;
  final String? genericId;
  final String? newBarcode;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  late final AppServices _services = AppScope.of(context);

  late int? _mealId = widget.mealId;
  late int? _foodId = widget.foodId;
  var _source = FoodSource.manual;
  RemoteProduct? _remote;
  GenericFood? _basic;

  late var _loading =
      widget.entryId != null || widget.foodId != null || widget.barcode != null || widget.genericId != null;
  var _saving = false;
  var _form = const FoodEntryForm();
  var _errors = <FormField, FieldError>{};
  _Product? _product;

  /// The loaded food or entry came without any nutrition value.
  var _noValues = false;

  /// The product to log could not be loaded.
  String? _loadFailure;

  var _densityOpen = false;
  final _controllers = <FormField, TextEditingController>{};

  bool get _editing => widget.entryId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.entryId != null) {
      await _loadEntry(widget.entryId!);
    } else if (widget.foodId != null) {
      await _loadSaved(widget.foodId!);
    } else if (widget.barcode != null) {
      await _loadProduct(widget.barcode!);
    } else if (widget.genericId != null) {
      await _loadBasic(widget.genericId!);
    }
  }

  void _loaded(FoodEntryForm form, NutritionFacts facts, _Product? product) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _form = form;
      _noValues = facts == NutritionFacts.unknown;
      _product = product;
    });
  }

  void _failed(String message) {
    if (mounted) {
      setState(() {
        _loading = false;
        _loadFailure = message;
      });
    }
  }

  _Product? _info(String? brand, String? imageUrl, FoodSource source, bool corrected) =>
      source == FoodSource.manual && brand == null
      ? null
      : (brand: brand, imageUrl: imageUrl, source: source, isCorrected: corrected);

  FoodEntryForm _formOf(NutritionFacts facts, String name, MeasureUnit? unit, double? density) => FoodEntryForm(
    name: name,
    energyKcal: toInputText(facts.energyKcal),
    protein: toInputText(facts.protein),
    carbs: toInputText(facts.carbs),
    fat: toInputText(facts.fat),
    fiber: toInputText(facts.fiber),
    saturatedFat: toInputText(facts.saturatedFat),
    sugars: toInputText(facts.sugars),
    salt: toInputText(facts.salt),
    nutritionUnit: unit,
    density: toInputText(density),
  );

  Future<void> _loadEntry(int id) async {
    final entry = await _services.log.getEntry(id);
    if (entry == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    _mealId = entry.mealId;
    _source = entry.source;
    // Only imported foods keep their link when edited; manual entries are re-matched on save.
    _foodId = entry.source == FoodSource.manual ? null : entry.foodId;
    final food = entry.foodId == null ? null : await _services.catalog.getFood(entry.foodId!);
    _loaded(
      _formOf(entry.per100, entry.foodName, entry.nutritionUnit, entry.densityGPerMl).copyWith(
        quantity: toInputText(entry.quantity),
        quantityUnit: () => entry.quantityUnit == entry.nutritionUnit ? null : entry.quantityUnit,
      ),
      entry.per100,
      _info(entry.foodBrand, food?.imageUrl, entry.source, food?.isCorrected ?? false),
    );
  }

  Future<void> _loadSaved(int id) async {
    final food = await _services.catalog.getFood(id);
    if (food == null) return _failed(lookupMessage(null));
    _source = food.source;
    // Saving must update this food, however the screen was reached.
    _foodId = food.id;
    var form = _formOf(food.per100, food.name, food.nutritionUnit, food.densityGPerMl);
    // Most foods are eaten in about the same amount, so start from the last one.
    final last = await _services.log.lastPortion(food.id);
    if (last != null) {
      final converted = last.unit != food.nutritionUnit;
      if (!converted || (food.nutritionUnit != null && food.densityGPerMl != null)) {
        form = form.copyWith(quantity: toInputText(last.quantity), quantityUnit: () => converted ? last.unit : null);
      }
    }
    _loaded(
      form,
      food.per100,
      _info(food.brand, food.imageUrl, food.source, food.isCorrected),
    );
  }

  /// A product from the online search. A saved copy wins (it may hold the user's corrections).
  Future<void> _loadProduct(String barcode) async {
    final saved = await _services.catalog.getFoodByBarcode(barcode);
    if (saved != null) return _loadSaved(saved.id);
    final RemoteProduct? product;
    try {
      product = await _services.catalog.findOnline(barcode);
    } on FoodLookupException catch (failure) {
      return _failed(lookupMessage(failure));
    }
    if (product == null) return _failed(lookupMessage(null));
    _remote = product;
    _source = FoodSource.openFoodFacts;
    _loaded(
      _formOf(product.per100, product.name, product.nutritionUnit, null),
      product.per100,
      _info(product.brand, product.imageUrl, FoodSource.openFoodFacts, false),
    );
  }

  /// A bundled basic food. A saved copy wins, as for online products.
  Future<void> _loadBasic(String id) async {
    final saved = await _services.catalog.getFoodByExternalId(id);
    if (saved != null) return _loadSaved(saved.id);
    final food = await _services.catalog.getGeneric(id);
    if (food == null) return _failed(lookupMessage(null));
    _basic = food;
    _source = FoodSource.usda;
    _loaded(
      _formOf(food.per100, food.nameRo, MeasureUnit.gram, null),
      food.per100,
      _info(null, null, FoodSource.usda, false),
    );
  }

  /// Applies an edit and clears the errors of the fields it touched.
  void _change(List<FormField> touched, FoodEntryForm form) => setState(() {
    _form = form;
    _errors = {..._errors}..removeWhere((field, _) => field == FormField.macros || touched.contains(field));
  });

  Future<void> _save() async {
    final mealId = _mealId;
    if (_saving || _loading || mealId == null) return;
    final validation = _form.validate(requireCore: _source == FoodSource.manual);
    if (validation is InvalidForm) {
      setState(() => _errors = validation.errors);
      return;
    }
    final entry = (validation as ValidForm).entry;
    final brand = _product?.brand;
    setState(() => _saving = true);

    final id = widget.entryId;
    // New portion of an imported or library food: store it (once) and keep any correction.
    final newBarcode = widget.newBarcode;
    final linked = newBarcode != null
        ? await _services.catalog.saveManualFood(
            barcode: newBarcode,
            name: entry.name,
            per100: entry.per100,
            unit: entry.nutritionUnit,
            density: entry.densityGPerMl,
          )
        : id == null && (_source != FoodSource.manual || _foodId != null)
        ? await _services.catalog.saveFood(
            foodId: _foodId,
            product: _remote,
            name: entry.name,
            brand: brand,
            per100: entry.per100,
            unit: entry.nutritionUnit,
            density: entry.densityGPerMl,
            basic: _basic,
          )
        : _foodId;
    final draft = FoodEntryDraft(
      foodName: entry.name,
      per100: entry.per100,
      quantity: entry.quantity,
      quantityUnit: entry.quantityUnit,
      nutritionUnit: entry.nutritionUnit,
      densityGPerMl: entry.densityGPerMl,
      mealId: mealId,
      foodId: linked,
      brand: brand,
      source: _source,
    );
    await (id == null ? _services.log.logFood(draft) : _services.log.updateEntry(id, draft));
    _close();
  }

  Future<void> _delete() async {
    if (await confirmDelete(context, 'Delete this entry?', 'This cannot be undone.')) {
      await _services.log.deleteEntry(widget.entryId!);
      _close();
    }
  }

  /// After saving or deleting, return to the tab rather than to the search screen.
  void _close() {
    if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
  }

  /// A controller that follows the form, including values set by a button.
  TextEditingController _controller(FormField field, String value) {
    final controller = _controllers.putIfAbsent(field, () => TextEditingController(text: value));
    if (controller.text != value) controller.text = value;
    return controller;
  }

  @override
  Widget build(BuildContext context) {
    final basis = _form.nutritionUnit;
    // Imported products may keep unknown values, so nothing is mandatory there.
    final coreRequired = _product == null || _product!.source == FoodSource.manual;
    final muted = context.colors.onSurfaceVariant;
    return SubScreen(
      title: _editing ? 'Edit entry' : 'Log food',
      actions: [
        if (_editing) IconButton(onPressed: _delete, tooltip: 'Delete', icon: const Icon(Icons.delete_outline)),
      ],
      children: [
        if (_loadFailure != null)
          Text(_loadFailure!, style: TextStyle(color: context.colors.error))
        else if (!_loading) ...[
          if (_product != null) _productHeader(_product!),
          if (widget.newBarcode != null)
            TextFormField(
              initialValue: widget.newBarcode,
              readOnly: true,
              decoration: const InputDecoration(labelText: 'Barcode'),
            ),
          TextField(
            controller: _controller(FormField.name_, _form.name),
            onChanged: (v) => _change([FormField.name_], _form.copyWith(name: v)),
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Food name', errorText: _error(FormField.name_)),
          ),
          const SectionHeader('Nutrition declaration'),
          Wrap(
            spacing: Spacing.xs,
            children: [
              for (final unit in MeasureUnit.values)
                FilterChip(
                  selected: unit == basis,
                  label: Text('Per 100 ${unitSymbol(unit)}'),
                  onSelected: (_) => _change(
                    [FormField.unit, FormField.quantity, FormField.density],
                    _form.copyWith(
                      nutritionUnit: () => unit,
                      quantityUnit: () => _form.quantityUnit == unit ? null : _form.quantityUnit,
                    ),
                  ),
                ),
            ],
          ),
          if (basis == null)
            Text(
              'Check the package: are these values per 100 g or per 100 ml?',
              style: context.text.bodySmall?.copyWith(
                color: _errors.containsKey(FormField.unit) ? context.colors.error : muted,
              ),
            ),
          // Keyed to the imported data, not the typed text, so the note stays while values are added.
          if (!coreRequired && _noValues)
            Text(
              'This product has no nutrition values. They are optional: choose 100 g or 100 ml above, enter the '
              'amount and save. You can also copy them from the package.',
              style: context.text.bodyMedium?.copyWith(color: muted),
            ),
          _nutritionTable(coreRequired),
          if (coreRequired) Text('* Required', style: context.text.bodySmall?.copyWith(color: muted)),
          if (_errors[FormField.macros] != null)
            Text(
              _errorText(_errors[FormField.macros]!),
              style: context.text.bodySmall?.copyWith(color: context.colors.error),
            ),
          const SectionHeader('Portion'),
          _numberField(FormField.quantity, 'Amount consumed', _form.quantity, switch (_form.quantityUnit ?? basis) {
            null => '',
            final unit => unitSymbol(unit),
          }, (v) => _form.copyWith(quantity: v)),
          if (basis != null) ..._densityConversion(basis),
          _calculated(),
          Padding(
            padding: const EdgeInsets.only(top: Spacing.md),
            child: FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
          ),
        ],
      ],
    );
  }

  String? _error(FormField field) => _errors[field] == null ? null : _errorText(_errors[field]!);

  Widget _numberField(
    FormField field,
    String label,
    String value,
    String suffix,
    FoodEntryForm Function(String) change,
  ) => TextField(
    controller: _controller(field, value),
    onChanged: (v) => _change([field, if (field == FormField.density) FormField.quantity], change(v)),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: _numberInput,
    decoration: InputDecoration(labelText: label, suffixText: suffix, errorText: _error(field)),
  );

  /// Lets the portion be given in the other unit; only then is a density needed.
  List<Widget> _densityConversion(MeasureUnit basis) {
    final consumed = _form.quantityUnit ?? basis;
    if (!_densityOpen && _form.density.isEmpty && consumed == basis && !_errors.containsKey(FormField.density)) {
      return [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _densityOpen = true),
            child: Text(basis == MeasureUnit.gram ? 'Measured the portion in ml?' : 'Weighed the portion in grams?'),
          ),
        ),
      ];
    }
    return [
      Text(
        'Density is how many grams one millilitre weighs. Pick the closest or type your own; the presets are '
        'approximate.',
        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
      ),
      Wrap(
        spacing: Spacing.xs,
        children: [
          for (final (label, density) in _typicalDensities)
            FilterChip(
              selected: _form.validDensity == density,
              label: Text(label),
              onSelected: (_) => _change([FormField.density], _form.copyWith(density: toInputText(density))),
            ),
        ],
      ),
      _numberField(FormField.density, 'Density, g/ml', _form.density, 'g/ml', (v) => _form.copyWith(density: v)),
      // The other unit is offered only with a known density (or to show an earlier choice that lacks one).
      if (_form.validDensity != null || consumed != basis)
        Wrap(
          spacing: Spacing.xs,
          children: [
            for (final unit in MeasureUnit.values)
              FilterChip(
                selected: unit == consumed,
                label: Text('Amount in ${unitSymbol(unit)}'),
                onSelected: (_) => _change([
                  FormField.quantity,
                  FormField.density,
                ], _form.copyWith(quantityUnit: () => unit == basis ? null : unit)),
              ),
          ],
        ),
    ];
  }

  Widget _nutritionTable(bool coreRequired) {
    Widget row(
      String label,
      FormField field,
      String value,
      FoodEntryForm Function(String) change, {
      String suffix = 'g',
      bool indented = false,
      bool last = false,
    }) {
      final name = coreRequired && _coreFields.contains(field) ? '$label *' : label;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.xxs),
        child: Row(
          spacing: Spacing.sm,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: indented ? Spacing.md : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: indented
                          ? context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)
                          : context.text.titleSmall,
                    ),
                    if (_errors[field] != null)
                      Text(_error(field)!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 128,
              child: Semantics(
                label: name,
                child: TextField(
                  controller: _controller(field, value),
                  onChanged: (v) => _change([field], change(v)),
                  textAlign: TextAlign.end,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: last ? TextInputAction.done : TextInputAction.next,
                  inputFormatters: _numberInput,
                  decoration: InputDecoration(
                    suffixText: suffix,
                    isDense: true,
                    enabledBorder: _errors[field] == null
                        ? null
                        : OutlineInputBorder(borderSide: BorderSide(color: context.colors.error)),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final form = _form;
    return Card(
      color: context.colors.surfaceContainer,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.xs),
        child: Column(
          children: [
            row('Calories', FormField.energy, form.energyKcal, (v) => _form.copyWith(energyKcal: v), suffix: 'kcal'),
            const Divider(),
            row('Fat', FormField.fat, form.fat, (v) => _form.copyWith(fat: v)),
            row(
              'Saturated fat',
              FormField.saturatedFat,
              form.saturatedFat,
              (v) => _form.copyWith(saturatedFat: v),
              indented: true,
            ),
            const Divider(),
            row('Carbohydrates', FormField.carbs, form.carbs, (v) => _form.copyWith(carbs: v)),
            row('Sugars', FormField.sugars, form.sugars, (v) => _form.copyWith(sugars: v), indented: true),
            const Divider(),
            row('Fiber (optional)', FormField.fiber, form.fiber, (v) => _form.copyWith(fiber: v)),
            const Divider(),
            row('Protein', FormField.protein, form.protein, (v) => _form.copyWith(protein: v)),
            const Divider(),
            row('Salt', FormField.salt, form.salt, (v) => _form.copyWith(salt: v), last: true),
          ],
        ),
      ),
    );
  }

  /// Photo, brand and data source of an imported food, with the required attribution.
  Widget _productHeader(_Product product) {
    final note = switch (product.source) {
      FoodSource.aiEstimate => 'Estimated by Claude. Weigh the food to make it accurate.',
      FoodSource.usda => 'Source: USDA FoodData Central. Average values; they vary with the cut, recipe and added oil.',
      FoodSource.openFoodFacts =>
        product.isCorrected
            ? 'Source: Open Food Facts, corrected by you.'
            : 'Source: Open Food Facts. Missing values can be filled in.',
      FoodSource.manual => null,
    };
    return Row(
      spacing: Spacing.md,
      children: [
        if (product.source == FoodSource.openFoodFacts) RemoteImage(product.imageUrl, size: 72),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Spacing.xxs,
            children: [
              if (product.brand != null) Text(product.brand!, style: context.text.titleSmall),
              if (note != null)
                Text(note, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _calculated() {
    final preview = _form.preview();
    final basis = _form.nutritionUnit;
    final colors = context.caloriqColors;
    final on = context.colors.onPrimaryContainer;
    Widget macro(String label, double? value, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.labelSmall?.copyWith(color: color)),
        Text(formatGrams(context, value), style: context.text.titleSmall?.copyWith(color: on)),
      ],
    );
    return Card(
      color: context.colors.primaryContainer,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: preview == null || basis == null
            ? Text(
                'Enter the nutrition values and the amount to see the totals.',
                style: context.text.bodyMedium?.copyWith(color: on),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.xs,
                children: [
                  Text(
                    'For ${formatAmount(context, parseDecimal(_form.quantity) ?? 0, _form.quantityUnit ?? basis)}',
                    style: context.text.labelMedium?.copyWith(color: on),
                  ),
                  Text(formatKcal(preview.energyKcal), style: context.text.headlineMedium?.copyWith(color: on)),
                  Wrap(
                    spacing: Spacing.md,
                    children: [
                      macro('Protein', preview.protein, colors.protein),
                      macro('Carbs', preview.carbs, colors.carbs),
                      macro('Fat', preview.fat, colors.fat),
                      macro('Fiber', preview.fiber, colors.fiber),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
