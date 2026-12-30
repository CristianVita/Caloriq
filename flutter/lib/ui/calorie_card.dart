import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/calorie_stats.dart';
import '../domain/dates.dart';
import '../domain/nutrition.dart';
import 'format.dart';
import 'theme.dart';

/// Average, days within the goal and one bar per day.
class CalorieCard extends StatefulWidget {
  const CalorieCard({super.key, required this.daily, required this.goal});

  final Map<LocalDate, NutrientTotal> daily;
  final int? goal;

  @override
  State<CalorieCard> createState() => _CalorieCardState();
}

class _CalorieCardState extends State<CalorieCard> {
  var _days = 7;

  @override
  Widget build(BuildContext context) {
    final today = LocalDate.fromDateTime(DateTime.now());
    final goal = widget.goal;
    final stats = calorieStats(widget.daily, today, _days, goal);
    // The chart ends with today, which the figures above it leave out.
    final bars = [for (var i = _days - 1; i >= 0; i--) widget.daily[today.plusDays(-i)]?.value];
    final top = [...bars.nonNulls, if (goal != null) goal.toDouble(), 1.0].reduce(math.max);
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);

    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(value, style: context.text.titleMedium),
          Text(label, style: muted, textAlign: TextAlign.center),
        ],
      ),
    );

    final average = stats.average;
    return Card(
      color: context.colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 7, label: Text('7 days')),
                ButtonSegment(value: 30, label: Text('30 days')),
              ],
              selected: {_days},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _days = s.single),
            ),
            Row(
              children: [
                stat(
                  'Average per day',
                  average == null ? unknownValue : '${stats.isComplete ? '' : '≥ '}${formatKcal(average)}',
                ),
                stat('Days logged', '${stats.days}'),
                if (stats.withinGoal != null) stat('Within goal', '${stats.withinGoal} of ${stats.days}'),
              ],
            ),
            SizedBox(
              height: 140,
              child: CustomPaint(
                painter: _Bars(
                  bars,
                  top,
                  goal?.toDouble(),
                  context.colors.primary,
                  context.colors.error,
                  context.colors.onSurfaceVariant,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDate(context, today.plusDays(1 - _days)), style: muted),
                Text('Today', style: muted),
              ],
            ),
            Text(
              goal == null
                  ? "Today is not counted in the figures until it is over."
                  : 'Line: your goal of ${formatKcal(goal.toDouble())}. Today is not counted until it is over.',
              style: muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _Bars extends CustomPainter {
  _Bars(this.values, this.top, this.goal, this.normal, this.over, this.line);

  final List<double?> values;
  final double top;
  final double? goal;
  final Color normal;
  final Color over;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / values.length;
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) continue;
      final rect = Rect.fromLTWH(i * slot + slot * 0.15, size.height * (1 - value / top), slot * 0.7, size.height * value / top);
      canvas.drawRRect(
        RRect.fromRectAndCorners(rect, topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
        Paint()..color = goal != null && value.round() > goal! ? over : normal,
      );
    }
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), Paint()..color = line);
    if (goal case final goal?) {
      final y = size.height * (1 - goal / top);
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = line
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.values.toString() != values.toString() || old.goal != goal || old.normal != normal || old.line != line;
}
