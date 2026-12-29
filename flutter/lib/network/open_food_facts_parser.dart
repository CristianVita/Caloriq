import 'dart:convert';

import '../domain/food.dart';
import '../domain/nutrition.dart';

/// Converts Open Food Facts JSON (Search-a-licious and product API) into [RemoteProduct]s.
abstract final class OpenFoodFactsParser {
  static const _kjPerKcal = 4.184;
  static const _sodiumToSalt = 2.5;
  static const _romaniaTag = 'en:romania';
  static const _maxKcal = 900.0;
  static const _maxGrams = 100.0;
  static const _maxGramsPer100Ml = 200.0;

  /// `{"hits": [...]}` from the search endpoint. Products without a name or barcode are skipped.
  static List<RemoteProduct> parseSearch(String body) {
    final hits = (jsonDecode(body) as Map<String, dynamic>)['hits'];
    if (hits is! List) return const [];
    return [for (final hit in hits.whereType<Map<String, dynamic>>()) ?_product(hit)];
  }

  /// `{"status": 1, "product": {...}}` from the product endpoint; null when not found.
  static RemoteProduct? parseProductResponse(String body) {
    final root = jsonDecode(body) as Map<String, dynamic>;
    if (_text(root['status']) != '1') return null;
    final product = root['product'];
    return product is Map<String, dynamic> ? _product(product) : null;
  }

  static RemoteProduct? _product(Map<String, dynamic> product) {
    final barcode = _text(product['code']);
    if (barcode == null || barcode.trim().isEmpty) return null;
    final name = (_text(product['product_name']) ?? _text(product['generic_name']))?.trim();
    if (name == null || name.isEmpty) return null;
    final countries = product['countries'] ?? product['countries_tags'];
    final unit = _referenceUnit(_text(product['nutrition_data_per']), _text(product['product_quantity_unit']));
    final image = _text(product['image_small_url']) ?? _text(product['image_front_small_url']);
    final nutriments = product['nutriments'];
    return RemoteProduct(
      barcode: barcode,
      name: name,
      brand: _firstBrand(product['brands']),
      imageUrl: image != null && image.startsWith('https://') ? image : null,
      per100: nutriments is Map<String, dynamic> ? _nutrition(nutriments, unit) : NutritionFacts.unknown,
      nutritionUnit: unit,
      sellsInRomania: countries is List
          ? countries.any((c) => _text(c) == _romaniaTag)
          : (_text(countries)?.split(',').any((c) => c.trim() == _romaniaTag) ?? false),
    );
  }

  /// Whether the `_100g` values are per 100 g or per 100 ml. The database has no
  /// single reliable field ("100g" is also its default for drinks), so the
  /// declared basis and the package unit must not contradict each other;
  /// otherwise the unit is unknown and the user decides.
  static MeasureUnit? _referenceUnit(String? dataPer, String? packageUnit) {
    final declared = dataPer?.toLowerCase();
    return switch (packageUnit?.toLowerCase()) {
      'ml' => declared != '100g' ? MeasureUnit.milliliter : null,
      'g' => declared != '100ml' ? MeasureUnit.gram : null,
      _ => declared == '100ml' ? MeasureUnit.milliliter : null,
    };
  }

  static NutritionFacts _nutrition(Map<String, dynamic> n, MeasureUnit? unit) {
    // 100 ml of a dense liquid (syrup, honey) can weigh well over 100 g.
    final max = unit == MeasureUnit.gram ? _maxGrams : _maxGramsPer100Ml;
    double? number(String key) {
      final value = double.tryParse(_text(n[key]) ?? '');
      return value != null && value.isFinite && value >= 0 ? value : null;
    }

    // Open Food Facts contains typing errors; implausible values are treated as unknown.
    double? grams(String key) {
      final value = number(key);
      return value != null && value <= max ? value : null;
    }

    final kj = number('energy-kj_100g');
    final kcal = number('energy-kcal_100g') ?? (kj == null ? null : kj / _kjPerKcal);
    final sodium = grams('sodium_100g');
    return NutritionFacts(
      energyKcal: kcal != null && kcal <= _maxKcal ? kcal : null,
      protein: grams('proteins_100g'),
      carbs: grams('carbohydrates_100g'),
      fat: grams('fat_100g'),
      fiber: grams('fiber_100g'),
      saturatedFat: grams('saturated-fat_100g'),
      sugars: grams('sugars_100g'),
      salt: grams('salt_100g') ?? (sodium == null ? null : sodium * _sodiumToSalt),
    );
  }

  static String? _text(Object? value) => value is String || value is num || value is bool ? value.toString() : null;

  /// Brands come as "A, B" (product API) or ["xx:A", "B"] (search); the first one is shown.
  static String? _firstBrand(Object? element) {
    final raw = element is List ? element.map(_text).nonNulls.firstOrNull : _text(element)?.split(',').firstOrNull;
    final brand = raw?.trim().replaceFirst(RegExp(r'^[a-z]{2}:'), '');
    return brand == null || brand.isEmpty ? null : brand;
  }
}
