/// Mass or volume. The two are never interchangeable: going from one to the
/// other needs the product's density.
///
/// As a food's *reference unit* it says whether nutrients are given per 100 g
/// or per 100 ml.
enum MeasureUnit {
  gram('GRAM'),
  milliliter('MILLILITER');

  const MeasureUnit(this.dbName);

  /// The text stored in the database (the Kotlin constant name).
  final String dbName;

  static MeasureUnit fromDb(String text) => values.firstWhere((v) => v.dbName == text);
}

/// [quantity] (in [unit]) expressed in the reference unit [basis] of a
/// nutrition declaration. Null when a conversion is needed and no positive
/// [densityGPerMl] is known.
double? amountInBasis(double quantity, MeasureUnit unit, MeasureUnit basis, double? densityGPerMl) {
  if (unit == basis) return quantity;
  if (densityGPerMl == null || densityGPerMl <= 0) return null;
  return basis == MeasureUnit.milliliter ? quantity / densityGPerMl : quantity * densityGPerMl;
}

/// Nutrient amounts. `null` means unknown, never zero: an unknown value must
/// not silently lower a total.
class NutritionFacts {
  const NutritionFacts({
    this.energyKcal,
    this.protein,
    this.carbs,
    this.fat,
    this.fiber,
    this.saturatedFat,
    this.sugars,
    this.salt,
  });

  static const unknown = NutritionFacts();

  final double? energyKcal;
  final double? protein;
  final double? carbs;
  final double? fat;
  final double? fiber;
  final double? saturatedFat;
  final double? sugars;
  final double? salt;

  /// Values for [amount] of a food whose facts are given per 100 of the same unit (g or ml).
  NutritionFacts scaledTo(double amount) {
    final factor = amount / 100.0;
    double? scale(double? value) => value == null ? null : value * factor;
    return NutritionFacts(
      energyKcal: scale(energyKcal),
      protein: scale(protein),
      carbs: scale(carbs),
      fat: scale(fat),
      fiber: scale(fiber),
      saturatedFat: scale(saturatedFat),
      sugars: scale(sugars),
      salt: scale(salt),
    );
  }

  List<double?> get _values => [energyKcal, protein, carbs, fat, fiber, saturatedFat, sugars, salt];

  @override
  bool operator ==(Object other) {
    if (other is! NutritionFacts) return false;
    for (var i = 0; i < _values.length; i++) {
      if (_values[i] != other._values[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_values);
}

/// Sum of one nutrient over several items.
class NutrientTotal {
  const NutrientTotal(this.value, {required this.isComplete});

  /// Sum of the known values; null if no item's value is known.
  final double? value;

  /// False when at least one item's value is unknown, so [value] is only a lower bound.
  final bool isComplete;
}

class NutritionTotals {
  const NutritionTotals._(this.energyKcal, this.protein, this.carbs, this.fat, this.fiber);

  factory NutritionTotals.of(List<NutritionFacts> items) => NutritionTotals._(
    _sum(items, (f) => f.energyKcal),
    _sum(items, (f) => f.protein),
    _sum(items, (f) => f.carbs),
    _sum(items, (f) => f.fat),
    _sum(items, (f) => f.fiber),
  );

  final NutrientTotal energyKcal;
  final NutrientTotal protein;
  final NutrientTotal carbs;
  final NutrientTotal fat;
  final NutrientTotal fiber;

  static NutrientTotal _sum(List<NutritionFacts> items, double? Function(NutritionFacts) selector) {
    if (items.isEmpty) return const NutrientTotal(0, isComplete: true);
    final known = items.map(selector).nonNulls.toList();
    return NutrientTotal(
      known.isEmpty ? null : known.fold<double>(0, (a, b) => a + b),
      isComplete: known.length == items.length,
    );
  }
}

/// Share of the energy coming from each macro, in whole percent adding up to 100.
typedef MacroShares = ({int protein, int carbs, int fat});

/// Uses 4 kcal per gram of protein and carbs and 9 per gram of fat. Returns null when a macro is
/// unknown for any food, or all are zero, because the split would be misleading.
MacroShares? macroShares(NutritionTotals totals) {
  final macros = [(totals.protein, 4), (totals.carbs, 4), (totals.fat, 9)];
  if (macros.any((m) => m.$1.value == null || !m.$1.isComplete)) return null;
  final energies = [for (final (total, kcalPerGram) in macros) total.value! * kcalPerGram];
  final sum = energies.fold<double>(0, (a, b) => a + b);
  if (sum <= 0) return null;
  final exact = [for (final energy in energies) energy / sum * 100];
  final percent = [for (final value in exact) value.floor()];
  // Largest remainders get the points lost to rounding down; ties keep their order.
  final order = [0, 1, 2]
    ..sort((a, b) {
      final byRemainder = (exact[b] - percent[b]).compareTo(exact[a] - percent[a]);
      return byRemainder != 0 ? byRemainder : a - b;
    });
  final missing = 100 - percent.fold<int>(0, (a, b) => a + b);
  for (final i in order.take(missing)) {
    percent[i]++;
  }
  return (protein: percent[0], carbs: percent[1], fat: percent[2]);
}
