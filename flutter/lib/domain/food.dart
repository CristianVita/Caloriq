import 'nutrition.dart';

/// Where a food or log entry came from. Stored as text, so later sources
/// (label scan, AI) can be added without a schema migration.
enum FoodSource {
  manual('MANUAL'),
  openFoodFacts('OPEN_FOOD_FACTS'),
  usda('USDA'),
  aiEstimate('AI_ESTIMATE');

  const FoodSource(this.dbName);

  /// The text stored in the database (the Kotlin constant name).
  final String dbName;

  static FoodSource fromDb(String text) => values.firstWhere((v) => v.dbName == text);
}

/// A saved food as shown in search results and on the entry screen.
class Food {
  const Food({
    required this.id,
    required this.name,
    required this.brand,
    required this.per100,
    required this.source,
    required this.barcode,
    required this.imageUrl,
    required this.isCorrected,
    required this.nutritionUnit,
    required this.densityGPerMl,
    this.externalId,
  });

  final int id;
  final String name;
  final String? brand;
  final NutritionFacts per100;
  final FoodSource source;
  final String? barcode;
  final String? imageUrl;
  final bool isCorrected;

  /// Null when unknown; the user is asked before logging.
  final MeasureUnit? nutritionUnit;
  final double? densityGPerMl;

  /// Identifier in the source database, if any.
  final String? externalId;
}

/// A basic food from the bundled list; values are per 100 g.
class GenericFood {
  const GenericFood({required this.id, required this.nameRo, required this.nameEn, required this.per100});

  /// Stable identifier, `usda:<FoodData Central id>`.
  final String id;
  final String nameRo;
  final String nameEn;
  final NutritionFacts per100;
}

/// A product found in the online food database, before it is saved locally.
class RemoteProduct {
  const RemoteProduct({
    required this.barcode,
    required this.name,
    required this.brand,
    required this.imageUrl,
    required this.per100,
    required this.sellsInRomania,
    this.nutritionUnit,
  });

  final String barcode;
  final String name;
  final String? brand;
  final String? imageUrl;

  /// Per 100 g or 100 ml (see [nutritionUnit]); null nutrients are not provided by the database.
  final NutritionFacts per100;
  final bool sellsInRomania;

  /// Reference unit of the declaration; null when the database does not say reliably.
  final MeasureUnit? nutritionUnit;
}

/// One logged portion of food, belonging to a meal (which owns the date and
/// time). Name, per-100 values, units and density are a snapshot taken when the
/// entry was saved, so later edits to the food do not change history.
class FoodEntry {
  const FoodEntry({
    required this.id,
    required this.foodId,
    required this.mealId,
    required this.foodName,
    required this.quantity,
    required this.per100,
    required this.source,
    this.foodBrand,
    this.quantityUnit = MeasureUnit.gram,
    this.nutritionUnit = MeasureUnit.gram,
    this.densityGPerMl,
  });

  final int id;
  final int? foodId;
  final int mealId;
  final String foodName;

  /// Amount consumed, in [quantityUnit].
  final double quantity;

  /// Per 100 g or per 100 ml, according to [nutritionUnit].
  final NutritionFacts per100;
  final FoodSource source;
  final String? foodBrand;
  final MeasureUnit quantityUnit;
  final MeasureUnit nutritionUnit;
  final double? densityGPerMl;

  /// Nutrition for the logged quantity; all unknown if it cannot be converted to the reference unit.
  NutritionFacts get nutrition {
    final amount = amountInBasis(quantity, quantityUnit, nutritionUnit, densityGPerMl);
    return amount == null ? NutritionFacts.unknown : per100.scaledTo(amount);
  }
}

/// What the user entered to create or update an entry.
class FoodEntryDraft {
  const FoodEntryDraft({
    required this.foodName,
    required this.per100,
    required this.quantity,
    required this.mealId,
    this.foodId,
    this.brand,
    this.source = FoodSource.manual,
    this.quantityUnit = MeasureUnit.gram,
    this.nutritionUnit = MeasureUnit.gram,
    this.densityGPerMl,
  });

  final String foodName;
  final NutritionFacts per100;
  final double quantity;
  final int mealId;

  /// Saved food this portion comes from; null creates or reuses a manual food.
  final int? foodId;
  final String? brand;
  final FoodSource source;
  final MeasureUnit quantityUnit;
  final MeasureUnit nutritionUnit;
  final double? densityGPerMl;
}
