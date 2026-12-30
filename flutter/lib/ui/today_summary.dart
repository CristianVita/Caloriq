import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/goals.dart';
import '../domain/nutrition.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

/// Today at a glance: a ring for the calories and one for each macro.
class TodaySummary extends StatelessWidget {
  const TodaySummary({super.key, required this.totals, required this.goals, this.burned = 0});

  final NutritionTotals totals;
  final DailyGoals? goals;

  /// Calories burned by activities that add to what may be eaten.
  final int burned;

  @override
  Widget build(BuildContext context) {
    final incomplete = [
      totals.energyKcal,
      totals.protein,
      totals.carbs,
      totals.fat,
      totals.fiber,
    ].any((t) => t.value != null && !t.isComplete);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        _panel(context, _calories(context)),
        _panel(context, _macros(context)),
        if (incomplete)
          Text(
            '≥ means some foods have unknown values for that nutrient.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
      ],
    );
  }

  Widget _panel(BuildContext context, Widget child) => Card(
    margin: EdgeInsets.zero,
    color: context.caloriqColors.card,
    child: Padding(padding: const EdgeInsets.all(Spacing.lg), child: child),
  );

  Widget _calories(BuildContext context) {
    final energy = totals.energyKcal;
    final eaten = energy.value ?? 0;
    final target = goals?.energyKcal;
    final goal = target == null ? null : target + burned;
    final over = goal != null && eaten > goal;
    final unknown = energy.value == null && (goal != null || eaten == 0 && !energy.isComplete);
    // Unknown calories make "left" an upper limit, "over" and "eaten" lower ones.
    final prefix = energy.value == null || energy.isComplete
        ? ''
        : goal != null && !over
        ? '≤ '
        : '≥ ';
    final accent = over ? context.colors.error : context.colors.primary;
    final muted = context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);

    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(value, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          Text(label, style: muted),
        ],
      ),
    );

    return Column(
      spacing: Spacing.md,
      children: [
        Animated(
          value: goal == null ? (eaten > 0 ? 1 : 0) : eaten / goal,
          builder: (context, filled) => _Ring(
            size: 200,
            width: 20,
            fraction: filled,
            colors: over
                ? [CaloriqColors.overStart, CaloriqColors.overEnd]
                : [const Color(0xFF34D399), context.colors.primary],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.local_fire_department, color: accent, size: 28),
                Animated(
                  value: goal == null ? eaten : (goal - eaten).abs(),
                  builder: (context, shown) => Text(
                    '$prefix${unknown ? unknownValue : kcalNumber(shown)}',
                    style: context.text.displayMedium?.copyWith(fontWeight: FontWeight.w800, color: accent),
                  ),
                ),
                Text(
                  goal == null
                      ? 'kcal eaten today'
                      : over
                      ? 'kcal over'
                      : 'kcal remaining',
                  style: muted,
                ),
              ],
            ),
          ),
        ),
        if (goal != null)
          Row(
            children: [
              stat('Eaten', formatTotal(energy, (v) => v == null ? unknownValue : kcalNumber(v))),
              SizedBox(height: 36, child: VerticalDivider(color: context.colors.outlineVariant)),
              stat('Goal', '$target'),
              if (burned > 0) ...[
                SizedBox(height: 36, child: VerticalDivider(color: context.colors.outlineVariant)),
                stat('Burned', '+$burned'),
              ],
            ],
          ),
      ],
    );
  }

  Widget _macros(BuildContext context) {
    final colors = context.caloriqColors;
    final shares = macroShares(totals);
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);

    Widget macro(String label, NutrientTotal total, int? goal, int? share, Color color) {
      final eaten = total.value ?? 0;
      // With a goal the ring shows progress towards it, without one the share of the calories.
      final hasGoal = goal != null && goal > 0;
      return Expanded(
        child: Column(
          spacing: Spacing.xs,
          children: [
            Animated(
              value: hasGoal ? eaten / goal : (share ?? 0) / 100,
              builder: (context, filled) => _Ring(
                size: 82,
                width: 9,
                fraction: filled,
                colors: [color, color],
                child: Text(
                  formatTotal(total, (v) => formatGrams(context, v)),
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            Text(label, style: context.text.labelLarge?.copyWith(color: color)),
            if (hasGoal)
              Text(
                eaten > goal ? '${formatGrams(context, eaten - goal)} over' : '${formatGrams(context, goal - eaten)} left',
                style: muted,
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        Text('Macros', style: context.text.titleMedium),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Spacing.xs,
          children: [
            macro('Protein', totals.protein, goals?.protein, shares?.protein, colors.protein),
            macro('Carbs', totals.carbs, goals?.carbs, shares?.carbs, colors.carbs),
            macro('Fat', totals.fat, goals?.fat, shares?.fat, colors.fat),
          ],
        ),
        if (shares != null) ...[
          Text('Where the calories come from', style: muted),
          Animated(
            value: 1,
            builder: (context, grown) => SegmentBar(
              parts: [
                (shares.protein / 100 * grown, colors.protein),
                (shares.carbs / 100 * grown, colors.carbs),
                (shares.fat / 100 * grown, colors.fat),
              ],
              track: context.colors.outlineVariant,
              height: 12,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (label, percent, color) in [
                ('Protein', shares.protein, colors.protein),
                ('Carbs', shares.carbs, colors.carbs),
                ('Fat', shares.fat, colors.fat),
              ])
                Text('$label $percent%', style: context.text.labelMedium?.copyWith(color: color)),
            ],
          ),
        ],
        if (totals.fiber.value != null)
          Text('Fiber: ${formatTotal(totals.fiber, (v) => formatGrams(context, v))}', style: muted),
      ],
    );
  }
}

/// A ring filled clockwise from the top up to [fraction], around [child].
class _Ring extends StatelessWidget {
  const _Ring({
    required this.size,
    required this.width,
    required this.fraction,
    required this.colors,
    required this.child,
  });

  final double size;
  final double width;
  final double fraction;
  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _RingPainter(fraction.clamp(0, 1), width, colors, colors.last.withValues(alpha: 0.15)),
      child: Padding(
        padding: EdgeInsets.all(width + Spacing.xxs),
        // Large text settings must not push the number over the ring.
        child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.width, this.colors, this.track);

  final double fraction;
  final double width;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = track;
    canvas.drawOval(rect, paint);
    if (fraction <= 0) return;
    paint
      ..color = colors.first
      // Turned so that the gradient starts at the top, like the arc.
      ..shader = SweepGradient(colors: colors, transform: const GradientRotation(-math.pi / 2)).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, fraction * 2 * math.pi, false, paint);
    // Round ends, drawn as dots: a round stroke cap would wrap around the gradient's seam.
    if (fraction < 1) {
      final radius = rect.width / 2;
      for (final (at, color) in [(0.0, colors.first), (fraction, Color.lerp(colors.first, colors.last, fraction)!)]) {
        final angle = at * 2 * math.pi - math.pi / 2;
        canvas.drawCircle(
          rect.center + Offset(math.cos(angle), math.sin(angle)) * radius,
          width / 2,
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.colors.first != colors.first || old.colors.last != colors.last || old.track != track;
}
