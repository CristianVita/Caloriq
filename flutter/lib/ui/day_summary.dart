import 'package:flutter/material.dart';

import '../domain/goals.dart';
import '../domain/nutrition.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

/// The day in one panel: calories left (or eaten, without targets) and the three macros.
class DaySummary extends StatelessWidget {
  const DaySummary({super.key, required this.totals, required this.goals});

  final NutritionTotals totals;
  final DailyGoals? goals;

  @override
  Widget build(BuildContext context) {
    final colors = context.caloriqColors;
    final text = context.text;
    const onHero = CaloriqColors.onHero;
    TextStyle? on(TextStyle? style, [Color color = onHero]) => style?.copyWith(color: color);

    final energy = totals.energyKcal;
    final eaten = energy.value ?? 0;
    final goal = goals?.energyKcal;
    final over = goal != null && eaten > goal;
    final unknown = energy.value == null && (goal != null || eaten == 0 && !energy.isComplete);
    final incomplete = [
      energy,
      totals.protein,
      totals.carbs,
      totals.fat,
      totals.fiber,
    ].any((t) => t.value != null && !t.isComplete);
    final start = over ? CaloriqColors.overStart : colors.heroStart;

    return Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [start, over ? CaloriqColors.overEnd : colors.heroEnd],
        ),
        boxShadow: [BoxShadow(color: start.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.md,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Animated(
                value: goal == null ? eaten : (goal - eaten).abs(),
                builder: (context, shown) {
                  final number = unknown ? unknownValue : kcalNumber(shown);
                  // Unknown calories make "left" an upper limit, "over" and "eaten" lower ones.
                  final prefix = energy.value == null || energy.isComplete
                      ? ''
                      : goal != null && !over
                      ? '≤ '
                      : '≥ ';
                  return Text('$prefix$number', style: on(text.displayLarge));
                },
              ),
              Text(
                goal == null
                    ? 'kcal eaten today'
                    : over
                    ? 'kcal over'
                    : 'kcal remaining',
                style: on(text.titleMedium),
              ),
            ],
          ),
          if (goal != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Spacing.xs,
              children: [
                Animated(
                  value: eaten / goal,
                  builder: (_, value) =>
                      SegmentBar(parts: [(value, onHero)], track: onHero.withValues(alpha: 0.25), height: 14),
                ),
                Text(
                  '${formatTotal(energy, (v) => v == null ? unknownValue : kcalNumber(v))} of $goal kcal',
                  style: on(text.bodyMedium),
                ),
              ],
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Spacing.md,
            children: [
              _macro(context, 'Protein', totals.protein, goals?.protein, CaloriqColors.heroProtein),
              _macro(context, 'Carbs', totals.carbs, goals?.carbs, CaloriqColors.heroCarbs),
              _macro(context, 'Fat', totals.fat, goals?.fat, CaloriqColors.heroFat),
            ],
          ),
          if (totals.fiber.value != null)
            Text('Fiber: ${formatTotal(totals.fiber, (v) => formatGrams(context, v))}', style: on(text.bodySmall)),
          if (incomplete) Text('≥ means some foods have unknown values for that nutrient.', style: on(text.bodySmall)),
        ],
      ),
    );
  }

  Widget _macro(BuildContext context, String label, NutrientTotal total, int? goal, Color color) {
    const onHero = CaloriqColors.onHero;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.xxs,
        children: [
          Text(label, style: context.text.labelLarge?.copyWith(color: color)),
          if (goal != null && goal > 0)
            Animated(
              value: (total.value ?? 0) / goal,
              builder: (_, value) =>
                  SegmentBar(parts: [(value, color)], track: onHero.withValues(alpha: 0.25), height: 8),
            ),
          Text(
            formatTotal(total, (v) => formatGrams(context, v)),
            style: context.text.titleMedium?.copyWith(color: onHero),
          ),
          if (goal != null) Text('of $goal g', style: context.text.labelSmall?.copyWith(color: onHero)),
        ],
      ),
    );
  }
}
