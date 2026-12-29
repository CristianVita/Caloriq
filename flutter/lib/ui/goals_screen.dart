import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/goals.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

int? _whole(String text, int min, int max) {
  final value = int.tryParse(text);
  return value != null && value >= min && value <= max ? value : null;
}

double? _measure(String text, double min, double max) {
  final value = double.tryParse(text.replaceAll(',', '.'));
  return value != null && value >= min && value <= max ? value : null;
}

/// Daily calorie and macro targets.
class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  late final _preferences = AppScope.of(context).preferences;
  late final DailyGoals? _saved = _preferences.value.goals;
  late final _energy = TextEditingController(text: _saved?.energyKcal.toString());
  late final _protein = TextEditingController(text: _saved?.protein?.toString());
  late final _carbs = TextEditingController(text: _saved?.carbs?.toString());
  late final _fat = TextEditingController(text: _saved?.fat?.toString());
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  var _sex = Sex.male;
  var _activity = ActivityLevel.light;
  var _goal = WeightGoal.maintain;
  var _invalidGoals = false;
  var _invalidProfile = false;

  @override
  void dispose() {
    for (final c in [_energy, _protein, _carbs, _fat, _age, _height, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (_invalidGoals || _invalidProfile) setState(() => _invalidGoals = _invalidProfile = false);
  }

  /// Fills the target fields from the body data; nothing is saved yet.
  void _calculate() {
    final age = _whole(_age.text, 18, 100);
    final height = _measure(_height.text, 120, 230);
    final weight = _measure(_weight.text, 35, 300);
    if (age == null || height == null || weight == null) {
      setState(() => _invalidProfile = true);
      return;
    }
    final goals = calculateGoals(
      BodyProfile(sex: _sex, ageYears: age, heightCm: height, weightKg: weight, activity: _activity, goal: _goal),
    );
    _energy.text = '${goals.energyKcal}';
    _protein.text = '${goals.protein}';
    _carbs.text = '${goals.carbs}';
    _fat.text = '${goals.fat}';
    _changed();
  }

  Future<void> _save() async {
    final energy = _whole(_energy.text, 500, 10000);
    final texts = [_protein.text, _carbs.text, _fat.text];
    final macros = [for (final text in texts) _whole(text, 0, 1500)];
    if (energy == null || [0, 1, 2].any((i) => texts[i].isNotEmpty && macros[i] == null)) {
      setState(() => _invalidGoals = true);
      return;
    }
    await _store(DailyGoals(energy, macros[0], macros[1], macros[2]));
  }

  Future<void> _store(DailyGoals? goals) async {
    await _preferences.setGoals(goals);
    if (mounted) Navigator.pop(context);
  }

  Widget _number(String label, TextEditingController controller, {bool decimal = false}) => TextField(
    controller: controller,
    onChanged: (_) => _changed(),
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]'))],
    decoration: InputDecoration(labelText: label),
  );

  Widget _chips<T>(Map<T, String> options, T selected, ValueChanged<T> onSelect) => Wrap(
    spacing: Spacing.xs,
    children: [
      for (final MapEntry(key: value, value: label) in options.entries)
        FilterChip(
          selected: value == selected,
          label: Text(label),
          onSelected: (_) {
            setState(() => onSelect(value));
            _changed();
          },
        ),
    ],
  );

  Widget _problem(String message) => Text(message, style: TextStyle(color: context.colors.error));

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'Daily goals',
    children: [
      const SectionHeader('Targets per day'),
      _number('Calories, kcal', _energy),
      _number('Protein, g (optional)', _protein),
      _number('Carbs, g (optional)', _carbs),
      _number('Fat, g (optional)', _fat),
      if (_invalidGoals) _problem('Enter 500 to 10000 kcal; macros are whole grams or empty.'),
      FilledButton(onPressed: _save, child: const Text('Save')),
      if (_saved != null) TextButton(onPressed: () => _store(null), child: const Text('Remove goals')),
      const SectionHeader('Calculate from body data'),
      Text(
        'An estimate for adults, not medical advice. These details are only used for the calculation and are not saved.',
        style: context.text.bodySmall,
      ),
      _chips({Sex.male: 'Male', Sex.female: 'Female'}, _sex, (v) => _sex = v),
      _number('Age, years', _age),
      _number('Height, cm', _height, decimal: true),
      _number('Weight, kg', _weight, decimal: true),
      Text('Activity', style: context.text.titleSmall),
      _chips(
        {
          ActivityLevel.sedentary: 'Mostly sitting',
          ActivityLevel.light: 'Light, 1–3 days',
          ActivityLevel.moderate: 'Moderate, 3–5 days',
          ActivityLevel.active: 'Active, 6–7 days',
        },
        _activity,
        (v) => _activity = v,
      ),
      Text('Goal', style: context.text.titleSmall),
      _chips(
        {WeightGoal.lose: 'Lose weight', WeightGoal.maintain: 'Maintain', WeightGoal.gain: 'Gain weight'},
        _goal,
        (v) => _goal = v,
      ),
      if (_invalidProfile) _problem('Enter age 18–100, height 120–230 cm and weight 35–300 kg.'),
      OutlinedButton(onPressed: _calculate, child: const Text('Calculate')),
    ],
  );
}
