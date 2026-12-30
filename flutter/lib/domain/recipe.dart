import 'food.dart';
import 'nutrition.dart';

/// One thing that goes into a recipe: [quantity] g or ml of a food described per 100 of the same unit.
class Ingredient {
  const Ingredient({required this.name, required this.per100, required this.quantity, this.unit = MeasureUnit.gram});

  final String name;
  final NutritionFacts per100;
  final double quantity;
  final MeasureUnit unit;

  NutritionFacts get nutrition => per100.scaledTo(quantity);
}

/// A dish cooked from [ingredients] and eaten as [portions] equal portions.
class Recipe {
  const Recipe({required this.id, required this.name, required this.portions, required this.ingredients});

  final int id;
  final String name;
  final int portions;
  final List<Ingredient> ingredients;

  /// The weight of one portion, to one decimal.
  double get portionGrams =>
      (ingredients.fold<double>(0, (sum, i) => sum + i.quantity) / portions * 10).round() / 10;

  /// Per 100 g of the dish. A nutrient unknown for any ingredient is unknown for the dish.
  NutritionFacts get per100 {
    final grams = portionGrams;
    double? of(double? Function(NutritionFacts) nutrient) {
      var sum = 0.0;
      for (final ingredient in ingredients) {
        final value = nutrient(ingredient.nutrition);
        if (value == null) return null;
        sum += value;
      }
      return grams <= 0 ? null : sum / portions / grams * 100;
    }

    return NutritionFacts(
      energyKcal: of((f) => f.energyKcal),
      protein: of((f) => f.protein),
      carbs: of((f) => f.carbs),
      fat: of((f) => f.fat),
      fiber: of((f) => f.fiber),
      saturatedFat: of((f) => f.saturatedFat),
      sugars: of((f) => f.sugars),
      salt: of((f) => f.salt),
    );
  }

  NutritionFacts get perPortion => per100.scaledTo(portionGrams);

  /// The diary entry for [count] portions, not yet in a meal.
  FoodEntry entry(double count) => FoodEntry(
    id: 0,
    foodId: null,
    mealId: 0,
    foodName: name,
    quantity: portionGrams * count,
    quantityUnit: MeasureUnit.gram,
    nutritionUnit: MeasureUnit.gram,
    densityGPerMl: null,
    per100: per100,
    source: FoodSource.manual,
    foodBrand: null,
  );
}
