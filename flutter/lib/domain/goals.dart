import 'dart:math';

/// What the user wants to eat in a day. Macro targets are optional, in grams.
class DailyGoals {
  const DailyGoals(this.energyKcal, this.protein, this.carbs, this.fat);

  final int energyKcal;
  final int? protein;
  final int? carbs;
  final int? fat;

  @override
  bool operator ==(Object other) =>
      other is DailyGoals &&
      other.energyKcal == energyKcal &&
      other.protein == protein &&
      other.carbs == carbs &&
      other.fat == fat;

  @override
  int get hashCode => Object.hash(energyKcal, protein, carbs, fat);

  @override
  String toString() => 'DailyGoals($energyKcal, $protein, $carbs, $fat)';
}

enum Sex { male, female }

/// Daily movement, with the usual multiplier applied to the resting energy.
enum ActivityLevel {
  sedentary(1.2),
  light(1.375),
  moderate(1.55),
  active(1.725);

  const ActivityLevel(this.factor);

  final double factor;
}

/// Calories added to (or taken from) what keeps the weight stable.
enum WeightGoal {
  lose(-500),
  maintain(0),
  gain(300);

  const WeightGoal(this.offsetKcal);

  final int offsetKcal;
}

class BodyProfile {
  const BodyProfile({
    required this.sex,
    required this.ageYears,
    required this.heightCm,
    required this.weightKg,
    required this.activity,
    required this.goal,
  });

  final Sex sex;
  final int ageYears;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activity;
  final WeightGoal goal;
}

const _proteinGPerKg = 1.6;
const _fatShare = 0.30;

/// Starting targets for an adult, estimated from body data: resting energy by
/// Mifflin-St Jeor, times the activity factor, plus the weight goal. Protein is
/// 1.6 g per kg, fat 30 % of the energy and carbohydrates the rest. An estimate,
/// not medical advice.
DailyGoals calculateGoals(BodyProfile p) {
  final resting = 10 * p.weightKg + 6.25 * p.heightCm - 5 * p.ageYears + (p.sex == Sex.male ? 5 : -161);
  // A deficit never goes below what the body uses at rest.
  final energy = max(resting * p.activity.factor + p.goal.offsetKcal, resting);
  final fat = energy * _fatShare / 9;
  final protein = min(_proteinGPerKg * p.weightKg, energy * (1 - _fatShare) / 4);
  final carbs = (energy - protein * 4 - fat * 9) / 4;
  return DailyGoals((energy / 10).round() * 10, protein.round(), max(carbs, 0.0).round(), fat.round());
}
