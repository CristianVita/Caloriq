import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/calorie_stats.dart';
import '../domain/dates.dart';
import '../domain/entry_form.dart';
import '../domain/nutrition.dart';
import '../domain/weight.dart';
import 'app_scope.dart';
import 'calorie_card.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Range {
  month('30 days', 30),
  quarter('90 days', 90),
  all('All', null);

  const _Range(this.label, this.days);

  final String label;
  final int? days;
}

LocalDate get _today => LocalDate.fromDateTime(DateTime.now());

String _kg(BuildContext context, double value) => '${gramsNumber(context, value)} kg';

/// "+0.4 kg", "−1.2 kg", or "—" without an earlier weight.
String _change(BuildContext context, double? value) {
  if (value == null) return unknownValue;
  final rounded = (value.abs() * 10).round() / 10;
  final sign = rounded == 0 ? '' : (value > 0 ? '+' : '−');
  return '$sign${_kg(context, rounded)}';
}

/// Weight (latest, changes, chart, history) and calories per day.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late final _weights = AppScope.of(context).weights;
  late final Stream<List<WeightEntry>> _entries = _weights.watch();
  late final _calories = _watchCalories();
  var _range = _Range.month;

  Stream<Map<LocalDate, NutrientTotal>> _watchCalories() {
    final services = AppScope.of(context);
    // Far enough for the longest period shown; later days are picked up on the next visit.
    final from = _today.plusDays(-31);
    final to = _today.plusDays(31);
    return services.database.watch(
      () async => dailyEnergy(await services.log.meals(from, to), await services.log.entries(from, to)),
    );
  }

  Future<void> _edit(WeightEntry? entry) async {
    final result = await showDialog<WeightEntry>(context: context, builder: (_) => WeightDialog(entry));
    if (result != null) await _weights.save(result, previous: entry?.date);
  }

  Future<void> _delete(WeightEntry entry) async {
    if (await confirmDelete(context, 'Delete weight?', '${formatDate(context, entry.date)} will be removed.')) {
      await _weights.delete(entry.date);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _entries,
    builder: (context, snapshot) {
      final entries = snapshot.data;
      return CaloriqScreen(
        title: 'Progress',
        children: [
          if (entries != null) ...[
            if (entries.isEmpty)
              const EmptyState(
                icon: Icons.monitor_weight_outlined,
                title: 'Track your weight',
                body: 'Add your weight now and then to see how it changes over time.',
              )
            else
              _summary(entries),
            FilledButton.icon(
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add),
              label: const Text('Add weight'),
            ),
            if (entries.isNotEmpty) _chart(entries),
            const SectionHeader('Calories'),
            _calorieSection(),
            if (entries.isNotEmpty) ...[const SectionHeader('Weight history'), _history(entries)],
          ],
        ],
      );
    },
  );

  Widget _calorieSection() => StreamBuilder(
    stream: _calories,
    builder: (context, snapshot) => ValueListenableBuilder(
      valueListenable: AppScope.of(context).preferences,
      builder: (context, prefs, _) {
        final daily = snapshot.data;
        if (daily == null) return const SizedBox.shrink();
        if (daily.isEmpty) {
          return Text(
            'Log what you eat and your daily calories will be charted here.',
            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
          );
        }
        return CalorieCard(daily: daily, goal: prefs.goals?.energyKcal);
      },
    ),
  );

  Widget _summary(List<WeightEntry> entries) {
    final latest = entries.last;
    Widget stat(String label, double? change) => Expanded(
      child: Column(
        children: [
          Text(_change(context, change), style: context.text.titleMedium),
          Text(label, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        ],
      ),
    );
    return Card(
      color: context.colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          spacing: Spacing.md,
          children: [
            Column(
              children: [
                Text(_kg(context, latest.kg), style: context.text.headlineMedium),
                Text(formatDayLabel(context, latest.date), style: context.text.bodySmall),
              ],
            ),
            Row(
              children: [
                stat('7 days', changeOver(entries, 7)),
                stat('30 days', changeOver(entries, 30)),
                stat('Since start', entries.length > 1 ? latest.kg - entries.first.kg : null),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chart(List<WeightEntry> entries) {
    final days = _range.days;
    final from = days == null ? entries.first.date : _today.plusDays(1 - days);
    final shown = [
      for (final e in entries)
        if (!e.date.isBefore(from)) e,
    ];
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Card(
      color: context.colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            SegmentedButton<_Range>(
              segments: [for (final r in _Range.values) ButtonSegment(value: r, label: Text(r.label))],
              selected: {_range},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _range = s.single),
            ),
            if (shown.isEmpty)
              SizedBox(
                height: 160,
                child: Center(child: Text('No weights in this period.', style: muted)),
              )
            else ...[
              Text('Highest ${_kg(context, shown.map((e) => e.kg).reduce(math.max))}', style: muted),
              SizedBox(
                height: 160,
                child: CustomPaint(painter: _WeightChart(shown, context.colors.primary, context.colors.outlineVariant)),
              ),
              Text('Lowest ${_kg(context, shown.map((e) => e.kg).reduce(math.min))}', style: muted),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatDate(context, shown.first.date), style: muted),
                  if (shown.length > 1) Text(formatDate(context, shown.last.date), style: muted),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _history(List<WeightEntry> entries) => Card(
    color: context.colors.surfaceContainerLow,
    child: Column(
      children: [
        for (final entry in entries.reversed)
          ListTile(
            title: Text(_kg(context, entry.kg)),
            subtitle: Text(formatDayLabel(context, entry.date)),
            onTap: () => _edit(entry),
            trailing: IconButton(
              onPressed: () => _delete(entry),
              tooltip: 'Delete weight',
              icon: const Icon(Icons.delete_outline),
            ),
          ),
      ],
    ),
  );
}

/// A line through the weights, placed by date; [entries] are oldest first and not empty.
class _WeightChart extends CustomPainter {
  _WeightChart(this.entries, this.line, this.grid);

  final List<WeightEntry> entries;
  final Color line;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    const dot = 4.0;
    final low = entries.map((e) => e.kg).reduce(math.min);
    final high = entries.map((e) => e.kg).reduce(math.max);
    final first = entries.first.date.epochDay;
    final span = entries.last.date.epochDay - first;

    Offset point(WeightEntry e) => Offset(
      span == 0 ? size.width / 2 : dot + (size.width - 2 * dot) * (e.date.epochDay - first) / span,
      high == low ? size.height / 2 : dot + (size.height - 2 * dot) * (high - e.kg) / (high - low),
    );

    final gridPaint = Paint()..color = grid;
    for (final y in [dot, size.height / 2, size.height - dot]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final path = Path()..addPolygon([for (final e in entries) point(e)], false);
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    // Dots would merge into a thick band when there are very many of them.
    if (entries.length <= 60) {
      for (final e in entries) {
        canvas.drawCircle(point(e), dot, Paint()..color = line);
      }
    }
  }

  @override
  bool shouldRepaint(_WeightChart old) => old.entries != entries || old.line != line || old.grid != grid;
}

/// Adds a weight, or edits [entry].
class WeightDialog extends StatefulWidget {
  const WeightDialog(this.entry, {super.key, this.date});

  final WeightEntry? entry;

  /// The day a new weight is for; today when null.
  final LocalDate? date;

  @override
  State<WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends State<WeightDialog> {
  late var _date = widget.entry?.date ?? widget.date ?? _today;
  late final _weight = TextEditingController(text: widget.entry == null ? '' : toInputText(widget.entry!.kg));
  String? _error;

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await pickDate(context, _date);
    if (date != null && mounted) setState(() => _date = date);
  }

  void _save() {
    final kg = parseWeight(_weight.text);
    if (kg == null || _date.isAfter(_today)) {
      setState(
        () => _error = kg == null
            ? 'Enter a weight between ${minWeightKg.round()} and ${maxWeightKg.round()} kg.'
            : 'The date cannot be in the future.',
      );
      return;
    }
    Navigator.pop(context, WeightEntry(_date, kg));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.entry == null ? 'Add weight' : 'Edit weight'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        TextField(
          controller: _weight,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(labelText: 'Weight', suffixText: 'kg', errorText: _error, errorMaxLines: 2),
        ),
        OutlinedButton.icon(
          onPressed: _pickDate,
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(formatDayLabel(context, _date)),
        ),
        Text('One weight is kept per day.', style: context.text.bodySmall),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
