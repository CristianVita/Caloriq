import 'package:caloriq/domain/barcodes.dart';
import 'package:caloriq/domain/dates.dart';
import 'package:caloriq/domain/entry_form.dart';
import 'package:caloriq/domain/food.dart';
import 'package:caloriq/domain/goals.dart';
import 'package:caloriq/domain/meal.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:caloriq/domain/photo_estimate.dart';
import 'package:flutter_test/flutter_test.dart';

const _g = MeasureUnit.gram;
const _ml = MeasureUnit.milliliter;

void main() {
  group('Barcodes', () {
    test('EAN codes are kept', () {
      expect(Barcodes.canonical('4006381333931'), '4006381333931');
      expect(Barcodes.canonical('96385074'), '96385074');
    });

    test('UPC-A becomes its EAN-13 form', () {
      expect(Barcodes.canonical('036000291452'), '0036000291452');
    });

    test('UPC-E is expanded for every zero suppression rule', () {
      expect(Barcodes.canonical('04252614', isUpcE: true), '0042100005264');
      expect(Barcodes.canonical('01234531', isUpcE: true), '0012300000451');
      expect(Barcodes.canonical('01234543', isUpcE: true), '0012340000053');
      expect(Barcodes.canonical('01234558', isUpcE: true), '0012345000058');
    });

    test('misreads and other codes are rejected', () {
      expect(Barcodes.canonical('4006381333932'), isNull); // wrong check digit
      expect(Barcodes.canonical('04252615', isUpcE: true), isNull);
      expect(Barcodes.canonical('12345'), isNull);
      expect(Barcodes.canonical('https://example.com'), isNull);
      expect(Barcodes.canonical(''), isNull);
    });

    test('UPC-A matches with and without the leading zero', () {
      expect(Barcodes.variants('0036000291452'), ['0036000291452', '036000291452']);
      expect(Barcodes.variants('036000291452'), ['036000291452', '0036000291452']);
      expect(Barcodes.variants('96385074'), ['96385074']);
    });
  });

  group('Goals', () {
    BodyProfile man({
      Sex sex = Sex.male,
      double weight = 80,
      ActivityLevel activity = ActivityLevel.sedentary,
      WeightGoal goal = WeightGoal.maintain,
    }) => BodyProfile(sex: sex, ageYears: 30, heightCm: 180, weightKg: weight, activity: activity, goal: goal);

    test('follows Mifflin-St Jeor', () {
      // Resting: 800 + 1125 - 150 + 5 = 1780; times 1.2 = 2136.
      expect(calculateGoals(man()), const DailyGoals(2140, 128, 246, 71));
      expect(calculateGoals(man(sex: Sex.female)).energyKcal, 1940);
    });

    test('a deficit never goes below the resting energy', () {
      expect(calculateGoals(man(goal: WeightGoal.lose)).energyKcal, 1780);
    });

    test('macros add up to the energy', () {
      for (final activity in ActivityLevel.values) {
        for (final goal in WeightGoal.values) {
          final g = calculateGoals(man(activity: activity, goal: goal, weight: 120));
          final fromMacros = g.protein! * 4 + g.carbs! * 4 + g.fat! * 9;
          expect(fromMacros, closeTo(g.energyKcal, 20), reason: '$activity $goal $g');
        }
      }
    });
  });

  group('Units', () {
    const facts = NutritionFacts(energyKcal: 100, protein: 4, fat: 2);
    FoodEntry entry(double quantity, MeasureUnit unit, MeasureUnit basis, [double? density]) => FoodEntry(
      id: 1,
      foodId: null,
      mealId: 1,
      foodName: 'X',
      quantity: quantity,
      per100: facts,
      source: FoodSource.manual,
      quantityUnit: unit,
      nutritionUnit: basis,
      densityGPerMl: density,
    );

    test('the same unit needs no density', () {
      expect(amountInBasis(250, _ml, _ml, null), 250);
      expect(entry(250, _ml, _ml).nutrition.energyKcal, 250);
    });

    test('grams and millilitres are not assumed equal', () {
      expect(amountInBasis(100, _g, _ml, null), isNull);
      expect(amountInBasis(100, _ml, _g, 0), isNull);
      expect(entry(100, _g, _ml).nutrition.energyKcal, isNull);
    });

    test('density converts in both directions', () {
      expect(amountInBasis(280, _g, _ml, 1.4), closeTo(200, 1e-9));
      expect(amountInBasis(200, _ml, _g, 1.4), closeTo(280, 1e-9));
      expect(entry(280, _g, _ml, 1.4).nutrition.energyKcal, closeTo(200, 1e-9));
      expect(entry(280, _g, _ml, 1.4).nutrition.carbs, isNull);
    });
  });

  group('Nutrition', () {
    const oats = NutritionFacts(energyKcal: 389, protein: 16.9, carbs: 66.3, fat: 6.9, fiber: 10.6);
    const noFiber = NutritionFacts(energyKcal: 389, protein: 16.9, carbs: 66.3, fat: 6.9);

    test('scales per 100 g values to a portion', () {
      final portion = oats.scaledTo(40);
      expect(portion.energyKcal, closeTo(155.6, 1e-9));
      expect(portion.protein, closeTo(6.76, 1e-9));
      expect(portion.carbs, closeTo(26.52, 1e-9));
      expect(portion.fat, closeTo(2.76, 1e-9));
      expect(portion.fiber, closeTo(4.24, 1e-9));
    });

    test('an unknown value stays unknown when scaled', () {
      expect(noFiber.scaledTo(250).fiber, isNull);
    });

    test('totals are incomplete when any value is unknown', () {
      final totals = NutritionTotals.of([oats.scaledTo(100), noFiber.scaledTo(100)]);
      expect(totals.energyKcal.value, closeTo(778, 1e-9));
      expect(totals.energyKcal.isComplete, isTrue);
      expect(totals.fiber.value, closeTo(10.6, 1e-9));
      expect(totals.fiber.isComplete, isFalse);
    });

    test('a total is unknown when all values are unknown', () {
      final totals = NutritionTotals.of([noFiber]);
      expect(totals.fiber.value, isNull);
      expect(totals.fiber.isComplete, isFalse);
    });

    test('totals of nothing are zero', () {
      final totals = NutritionTotals.of([]);
      expect(totals.energyKcal.value, 0);
      expect(totals.energyKcal.isComplete, isTrue);
    });
  });

  group('Macro shares', () {
    NutritionTotals totals(List<(double?, double?, double?)> macros) => NutritionTotals.of([
      for (final (protein, carbs, fat) in macros) NutritionFacts(protein: protein, carbs: carbs, fat: fat),
    ]);

    test('shares are by energy', () {
      // 36 + 36 + 72 kcal.
      expect(macroShares(totals([(9, 9, 8)])), (protein: 25, carbs: 25, fat: 50));
    });

    test('rounded shares add up to 100', () {
      final shares = macroShares(totals([(9, 9, 4)]))!;
      expect(shares.protein + shares.carbs + shares.fat, 100);
    });

    test('unknown or empty macros give no split', () {
      expect(macroShares(totals([(1, 1, 1), (1, null, 1)])), isNull);
      expect(macroShares(totals([(0, 0, 0)])), isNull);
    });
  });

  group('Meals', () {
    test('every category and date survives the trip through a meal id', () {
      for (final date in [LocalDate(1969, 12, 31), LocalDate(1970, 1, 1), LocalDate(2026, 12, 29)]) {
        for (final category in MealCategory.values) {
          final meal = PendingMeal(category, date);
          expect(PendingMeal.fromMealId(meal.toMealId()), meal);
        }
      }
      expect(PendingMeal(MealCategory.breakfast, LocalDate(2026, 12, 29)).toMealId(), isNegative);
    });

    test('real meal ids are not pending', () {
      expect(PendingMeal.fromMealId(1), isNull);
    });

    test('the category follows the time of day', () {
      expect(PendingMeal.categoryAt(const LocalTime(8, 0)), MealCategory.breakfast);
      expect(PendingMeal.categoryAt(const LocalTime(13, 0)), MealCategory.lunch);
      expect(PendingMeal.categoryAt(const LocalTime(17, 0)), MealCategory.snack);
      expect(PendingMeal.categoryAt(const LocalTime(20, 0)), MealCategory.dinner);
      expect(PendingMeal.categoryAt(const LocalTime(2, 0)), MealCategory.snack);
    });

    test('sections keep the meal order, including several snacks and empty meals', () {
      final date = LocalDate(2026, 12, 11);
      Meal meal(int id, MealCategory category, int hour) =>
          Meal(id: id, category: category, customName: null, date: date, time: LocalTime(hour, 0));
      final meals = [
        meal(1, MealCategory.breakfast, 8),
        meal(2, MealCategory.snack, 11),
        meal(3, MealCategory.snack, 16),
        meal(4, MealCategory.dinner, 20),
      ];
      FoodEntry entry(int id, int mealId, double kcal, double grams) => FoodEntry(
        id: id,
        foodId: null,
        mealId: mealId,
        foodName: 'Food $id',
        quantity: grams,
        per100: NutritionFacts(energyKcal: kcal, protein: 1, carbs: 1, fat: 1),
        source: FoodSource.manual,
      );
      final sections = mealSections(meals, [entry(1, 3, 100, 50), entry(2, 1, 200, 100), entry(3, 3, 400, 25)]);
      expect(sections.map((s) => s.meal), meals);
      expect(sections[1].entries, isEmpty);
      expect(sections[2].totals.energyKcal.value, closeTo(150, 1e-9));
    });
  });

  group('Photo estimate', () {
    test('reads a list surrounded by text and code fences', () {
      final food = parsePhotoEstimate(
        'Here you go:\n```json\n[{"name":" Ceafă ","grams":180,"kcal_100g":260,"protein_100g":25,"carbs_100g":0,"fat_100g":17}]\n```',
      ).single;
      expect(food.name, 'Ceafă');
      expect(food.grams, 180);
      expect(food.per100.energyKcal, 260);
      expect(food.per100.fiber, isNull);
    });

    test('finds the list after other brackets', () {
      const answer = 'I looked at your [meal]. Here it is: [{"name":"Orez [fiert]","grams":"150"}] Enjoy [1].';
      expect(parsePhotoEstimate(answer).single.name, 'Orez [fiert]');
    });

    test('skips impossible items', () {
      final foods = parsePhotoEstimate(
        '[{"name":"","grams":10},{"name":"a","grams":0},{"name":"b","grams":50,"fat_100g":80,"protein_100g":40},'
        '{"name":"c","grams":50,"kcal_100g":5000}, "x"]',
      );
      expect(foods.map((f) => f.name), ['c']);
      expect(foods.single.per100.energyKcal, isNull);
    });

    test('other text gives nothing', () {
      for (final text in ['This is a photo of my meal.', '[not json]', '']) {
        expect(parsePhotoEstimate(text), isEmpty);
      }
    });
  });

  group('Entry form', () {
    const valid = FoodEntryForm(
      name: '  Rolled oats ',
      energyKcal: '389',
      protein: '16,9',
      carbs: '66.3',
      fat: '6.9',
      quantity: '40',
    );
    ValidFoodEntry entryOf(FoodEntryForm form, {bool requireCore = true}) =>
        (form.validate(requireCore: requireCore) as ValidForm).entry;
    Map<FormField, FieldError> errorsOf(FoodEntryForm form) => (form.validate() as InvalidForm).errors;

    test('a valid form parses comma and dot and trims the name', () {
      final entry = entryOf(valid);
      expect(entry.name, 'Rolled oats');
      expect(entry.per100.protein, 16.9);
      expect(entry.quantity, 40);
    });

    test('blank fiber is unknown, not zero', () {
      expect(entryOf(valid).per100.fiber, isNull);
    });

    test('required fields are reported', () {
      final errors = errorsOf(const FoodEntryForm());
      expect(errors.keys.toSet(), {
        FormField.name_,
        FormField.energy,
        FormField.protein,
        FormField.carbs,
        FormField.fat,
        FormField.quantity,
      });
      expect(errors.values, everyElement(FieldError.required));
    });

    test('rejects invalid and out of range values', () {
      final errors = errorsOf(valid.copyWith(energyKcal: '1.2.3', fat: '101', quantity: '0'));
      expect(errors[FormField.energy], FieldError.invalidNumber);
      expect(errors[FormField.fat], FieldError.outOfRange);
      expect(errors[FormField.quantity], FieldError.outOfRange);
    });

    test('rejects macros above 100 g per 100 g', () {
      final errors = errorsOf(valid.copyWith(protein: '50', carbs: '40', fat: '20'));
      expect(errors[FormField.macros], FieldError.macrosExceed100);
    });

    test('the preview scales typed values and keeps unknowns', () {
      final preview = valid.preview()!;
      expect(preview.energyKcal, closeTo(155.6, 1e-9));
      expect(preview.fiber, isNull);
      expect(valid.copyWith(quantity: '').preview(), isNull);
    });

    test('an imported product may leave core values unknown', () {
      const form = FoodEntryForm(name: 'Product', quantity: '50', salt: '0,8');
      expect(form.validate(), isA<InvalidForm>());
      final entry = entryOf(form, requireCore: false);
      expect(entry.per100.energyKcal, isNull);
      expect(entry.per100.protein, isNull);
      expect(entry.per100.salt, 0.8);
      expect(entry.per100.sugars, isNull);
    });

    test('optional nutrients are range checked', () {
      expect(errorsOf(valid.copyWith(sugars: '120'))[FormField.sugars], FieldError.outOfRange);
    });

    test('a millilitre food keeps its units', () {
      final entry = entryOf(valid.copyWith(nutritionUnit: () => _ml));
      expect(entry.nutritionUnit, _ml);
      expect(entry.quantityUnit, _ml);
      expect(entry.densityGPerMl, isNull);
    });

    test('an unknown reference unit must be chosen', () {
      final form = valid.copyWith(nutritionUnit: () => null);
      expect(errorsOf(form)[FormField.unit], FieldError.required);
      expect(form.preview(), isNull);
    });

    test('converting needs a plausible density', () {
      final form = valid.copyWith(nutritionUnit: () => _ml, quantityUnit: () => _g, quantity: '103');
      expect(errorsOf(form)[FormField.density], FieldError.densityNeeded);
      expect(form.preview(), isNull);
      expect(errorsOf(form.copyWith(density: '30'))[FormField.density], FieldError.outOfRange);

      final dense = form.copyWith(density: '1,03');
      final entry = entryOf(dense);
      expect(entry.quantityUnit, _g);
      expect(entry.quantity, 103); // stored as typed, not converted
      expect(dense.preview()!.energyKcal, closeTo(389, 1e-9)); // 103 g = 100 ml
    });

    test('dense liquids may exceed 100 g per 100 ml', () {
      final syrup = valid.copyWith(protein: '0', carbs: '120', fat: '0');
      expect(syrup.validate(), isA<InvalidForm>());
      expect(syrup.copyWith(nutritionUnit: () => _ml).validate(), isA<ValidForm>());
    });

    test('input text drops the trailing zero', () {
      expect(toInputText(150), '150');
      expect(toInputText(16.9), '16.9');
      expect(toInputText(null), '');
    });
  });
}
