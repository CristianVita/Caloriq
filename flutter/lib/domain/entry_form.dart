import 'nutrition.dart';

/// Raw text of the entry form, as typed by the user.
class FoodEntryForm {
  const FoodEntryForm({
    this.name = '',
    this.energyKcal = '',
    this.protein = '',
    this.carbs = '',
    this.fat = '',
    this.fiber = '',
    this.saturatedFat = '',
    this.sugars = '',
    this.salt = '',
    this.quantity = '',
    this.nutritionUnit = MeasureUnit.gram,
    this.quantityUnit,
    this.density = '',
  });

  final String name;
  final String energyKcal;
  final String protein;
  final String carbs;
  final String fat;
  final String fiber;
  final String saturatedFat;
  final String sugars;
  final String salt;
  final String quantity;

  /// Whether the nutrients are per 100 g or per 100 ml; null until the user says.
  final MeasureUnit? nutritionUnit;

  /// Unit of [quantity]; null means the same as [nutritionUnit].
  final MeasureUnit? quantityUnit;

  /// Grams per millilitre; only needed when [quantityUnit] differs from [nutritionUnit].
  final String density;

  /// The units are passed as functions so that they can be set back to null.
  FoodEntryForm copyWith({
    String? name,
    String? energyKcal,
    String? protein,
    String? carbs,
    String? fat,
    String? fiber,
    String? saturatedFat,
    String? sugars,
    String? salt,
    String? quantity,
    MeasureUnit? Function()? nutritionUnit,
    MeasureUnit? Function()? quantityUnit,
    String? density,
  }) => FoodEntryForm(
    name: name ?? this.name,
    energyKcal: energyKcal ?? this.energyKcal,
    protein: protein ?? this.protein,
    carbs: carbs ?? this.carbs,
    fat: fat ?? this.fat,
    fiber: fiber ?? this.fiber,
    saturatedFat: saturatedFat ?? this.saturatedFat,
    sugars: sugars ?? this.sugars,
    salt: salt ?? this.salt,
    quantity: quantity ?? this.quantity,
    nutritionUnit: nutritionUnit == null ? this.nutritionUnit : nutritionUnit(),
    quantityUnit: quantityUnit == null ? this.quantityUnit : quantityUnit(),
    density: density ?? this.density,
  );

  /// A density in the accepted range, or null.
  double? get validDensity {
    final value = parseDecimal(density);
    return value != null && value >= minDensity && value <= maxDensity ? value : null;
  }

  /// [requireCore]: calories, protein, carbs and fat must be filled. True for
  /// foods typed by hand; false for imported products, whose missing values stay
  /// unknown until the user corrects them.
  FormValidation validate({bool requireCore = true}) {
    final errors = <FormField, FieldError>{};

    double? number(FormField field, String text, double max, {required bool required, double min = 0}) {
      if (text.trim().isEmpty) {
        if (required) errors[field] = FieldError.required;
        return null;
      }
      final value = parseDecimal(text);
      if (value == null) {
        errors[field] = FieldError.invalidNumber;
      } else if (value < min || value > max) {
        errors[field] = FieldError.outOfRange;
      }
      return value;
    }

    final maxGrams = nutritionUnit == MeasureUnit.milliliter ? maxGramsPer100Ml : maxGramsPer100G;
    double? grams(FormField field, String text, bool required) => number(field, text, maxGrams, required: required);

    if (name.trim().isEmpty) errors[FormField.name_] = FieldError.required;
    if (nutritionUnit == null) errors[FormField.unit] = FieldError.required;
    final energy = number(FormField.energy, energyKcal, maxKcalPer100, required: requireCore);
    final proteinValue = grams(FormField.protein, protein, requireCore);
    final carbsValue = grams(FormField.carbs, carbs, requireCore);
    final fatValue = grams(FormField.fat, fat, requireCore);
    final fiberValue = grams(FormField.fiber, fiber, false);
    final saturatedValue = grams(FormField.saturatedFat, saturatedFat, false);
    final sugarsValue = grams(FormField.sugars, sugars, false);
    final saltValue = grams(FormField.salt, salt, false);
    final densityValue = number(FormField.density, density, maxDensity, required: false, min: minDensity);
    final quantityValue = number(FormField.quantity, quantity, maxPortion, required: true);
    if (quantityValue == 0) errors[FormField.quantity] = FieldError.outOfRange;

    final consumedUnit = quantityUnit ?? nutritionUnit;
    if (consumedUnit != nutritionUnit && density.trim().isEmpty) {
      errors[FormField.density] = FieldError.densityNeeded;
    }

    if (proteinValue != null &&
        carbsValue != null &&
        fatValue != null &&
        proteinValue + carbsValue + fatValue > maxGrams) {
      errors[FormField.macros] = FieldError.macrosExceed100;
    }

    if (errors.isNotEmpty) return InvalidForm(errors);
    return ValidForm(
      ValidFoodEntry(
        name: name.trim(),
        per100: NutritionFacts(
          energyKcal: energy,
          protein: proteinValue,
          carbs: carbsValue,
          fat: fatValue,
          fiber: fiberValue,
          saturatedFat: saturatedValue,
          sugars: sugarsValue,
          salt: saltValue,
        ),
        quantity: quantityValue!,
        quantityUnit: consumedUnit!,
        nutritionUnit: nutritionUnit!,
        densityGPerMl: densityValue,
      ),
    );
  }

  /// Live totals for the typed amount; fields that are blank or invalid stay
  /// unknown. Null while the amount cannot be related to the nutrition values
  /// (no amount, no reference unit, or a conversion without a density).
  NutritionFacts? preview() {
    final portion = parseDecimal(quantity);
    final basis = nutritionUnit;
    if (portion == null || portion <= 0 || basis == null) return null;
    final amount = amountInBasis(portion, quantityUnit ?? basis, basis, validDensity);
    if (amount == null) return null;
    return NutritionFacts(
      energyKcal: parseDecimal(energyKcal),
      protein: parseDecimal(protein),
      carbs: parseDecimal(carbs),
      fat: parseDecimal(fat),
      fiber: parseDecimal(fiber),
      saturatedFat: parseDecimal(saturatedFat),
      sugars: parseDecimal(sugars),
      salt: parseDecimal(salt),
    ).scaledTo(amount);
  }
}

/// `name_` because every enum already has a `name`.
enum FormField {
  name_,
  energy,
  protein,
  carbs,
  fat,
  fiber,
  saturatedFat,
  sugars,
  salt,
  quantity,
  unit,
  density,
  macros,
}

enum FieldError { required, invalidNumber, outOfRange, densityNeeded, macrosExceed100 }

class ValidFoodEntry {
  const ValidFoodEntry({
    required this.name,
    required this.per100,
    required this.quantity,
    required this.quantityUnit,
    required this.nutritionUnit,
    required this.densityGPerMl,
  });

  final String name;
  final NutritionFacts per100;
  final double quantity;
  final MeasureUnit quantityUnit;
  final MeasureUnit nutritionUnit;
  final double? densityGPerMl;
}

sealed class FormValidation {
  const FormValidation();
}

class ValidForm extends FormValidation {
  const ValidForm(this.entry);

  final ValidFoodEntry entry;
}

class InvalidForm extends FormValidation {
  const InvalidForm(this.errors);

  final Map<FormField, FieldError> errors;
}

const maxKcalPer100 = 900.0;
const maxGramsPer100G = 100.0;

/// 100 ml of a dense liquid (syrup, honey) weighs well over 100 g.
const maxGramsPer100Ml = 200.0;
const maxPortion = 10000.0;
const minDensity = 0.1;
const maxDensity = 3.0;

/// Accepts both "12.5" and "12,5". Returns null for blank or invalid text.
double? parseDecimal(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  return value != null && value.isFinite ? value : null;
}

/// Text for an existing value, without a trailing ".0".
String toInputText(double? value) {
  if (value == null) return '';
  final text = value.toString();
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}
