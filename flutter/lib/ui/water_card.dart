import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/water.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// Glasses of water drunk on [date].
class WaterCard extends StatefulWidget {
  const WaterCard({super.key, required this.date});

  final LocalDate date;

  @override
  State<WaterCard> createState() => _WaterCardState();
}

class _WaterCardState extends State<WaterCard> {
  late final _water = AppScope.of(context).water;
  late Stream<int> _drunk = _water.watch(widget.date);

  @override
  void didUpdateWidget(WaterCard old) {
    super.didUpdateWidget(old);
    if (old.date != widget.date) _drunk = _water.watch(widget.date);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final blue = dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    return StreamBuilder(
      stream: _drunk,
      builder: (context, snapshot) {
        final drunk = snapshot.data ?? 0;
        return Card(
          margin: EdgeInsets.zero,
          color: context.caloriqColors.card,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Spacing.md,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Water', style: context.text.titleMedium),
                    Text(
                      '$drunk of $waterGoalMl ml',
                      style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var glass = 1; glass <= waterGoalMl ~/ glassMl; glass++)
                      Icon(
                        drunk >= glass * glassMl ? Icons.water_drop : Icons.water_drop_outlined,
                        color: drunk >= glass * glassMl ? blue : context.colors.outlineVariant,
                        size: 28,
                      ),
                  ],
                ),
                Animated(
                  value: drunk / waterGoalMl,
                  builder: (context, filled) =>
                      SegmentBar(parts: [(filled, blue)], track: blue.withValues(alpha: 0.15), height: 10),
                ),
                Row(
                  spacing: Spacing.sm,
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _water.add(widget.date, glassMl),
                        child: const Text('+ $glassMl ml'),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: drunk == 0 ? null : () => _water.add(widget.date, -glassMl),
                      child: const Text('− $glassMl'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
