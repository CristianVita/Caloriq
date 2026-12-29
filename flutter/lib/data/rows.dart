import '../domain/dates.dart';
import '../domain/food.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';

/// Conversions between database rows and the domain classes.
typedef Row = Map<String, Object?>;

double? _real(Object? value) => (value as num?)?.toDouble();

NutritionFacts factsOf(Row row) => NutritionFacts(
  energyKcal: _real(row['energy_kcal_100g']),
  protein: _real(row['protein_g_100g']),
  carbs: _real(row['carbs_g_100g']),
  fat: _real(row['fat_g_100g']),
  fiber: _real(row['fiber_g_100g']),
  saturatedFat: _real(row['saturated_fat_g_100g']),
  sugars: _real(row['sugars_g_100g']),
  salt: _real(row['salt_g_100g']),
);

Row factsColumns(NutritionFacts f) => {
  'energy_kcal_100g': f.energyKcal,
  'protein_g_100g': f.protein,
  'carbs_g_100g': f.carbs,
  'fat_g_100g': f.fat,
  'fiber_g_100g': f.fiber,
  'saturated_fat_g_100g': f.saturatedFat,
  'sugars_g_100g': f.sugars,
  'salt_g_100g': f.salt,
};

MeasureUnit? _unitOrNull(Object? value) => value == null ? null : MeasureUnit.fromDb(value as String);

Food foodOf(Row row) => Food(
  id: row['id'] as int,
  name: row['name'] as String,
  brand: row['brand'] as String?,
  per100: factsOf(row),
  source: FoodSource.fromDb(row['source'] as String),
  barcode: row['barcode'] as String?,
  imageUrl: row['image_url'] as String?,
  isCorrected: row['is_corrected'] == 1,
  nutritionUnit: _unitOrNull(row['nutrition_unit']),
  densityGPerMl: _real(row['density_g_per_ml']),
  externalId: row['external_id'] as String?,
);

Meal mealOf(Row row) => Meal(
  id: row['id'] as int,
  category: MealCategory.fromDb(row['category'] as String),
  customName: row['name'] as String?,
  date: LocalDate.parse(row['date'] as String),
  time: LocalTime.parse(row['time'] as String),
);

Row mealColumns(MealDraft draft) {
  final name = draft.customName?.trim();
  return {
    'category': draft.category.dbName,
    'name': name == null || name.isEmpty ? null : name,
    'date': draft.date.toString(),
    'time': draft.time.toString(),
  };
}

FoodEntry entryOf(Row row) => FoodEntry(
  id: row['id'] as int,
  foodId: row['food_id'] as int?,
  mealId: row['meal_id'] as int,
  foodName: row['food_name'] as String,
  quantity: _real(row['quantity_g'])!,
  quantityUnit: MeasureUnit.fromDb(row['quantity_unit'] as String),
  nutritionUnit: MeasureUnit.fromDb(row['nutrition_unit'] as String),
  densityGPerMl: _real(row['density_g_per_ml']),
  per100: factsOf(row),
  source: FoodSource.fromDb(row['source'] as String),
  foodBrand: row['food_brand'] as String?,
);
