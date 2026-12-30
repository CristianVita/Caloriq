import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/meal.dart';
import 'app_scope.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

const _maxNameLength = 40;

/// Creates or edits a meal: category, optional custom name, date and time.
Future<MealDraft?> showMealDialog(BuildContext context, {required bool isEditing, required MealDraft initial}) =>
    showDialog<MealDraft>(
      context: context,
      builder: (_) => _MealDialog(isEditing: isEditing, initial: initial),
    );

class _MealDialog extends StatefulWidget {
  const _MealDialog({required this.isEditing, required this.initial});

  final bool isEditing;
  final MealDraft initial;

  @override
  State<_MealDialog> createState() => _MealDialogState();
}

class _MealDialogState extends State<_MealDialog> {
  late var _category = widget.initial.category;
  late var _date = widget.initial.date;
  late var _time = widget.initial.time;
  late final _name = TextEditingController(text: widget.initial.customName);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    Navigator.pop(
      context,
      MealDraft(category: _category, customName: name.isEmpty ? null : name, date: _date, time: _time),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.isEditing ? 'Edit meal' : 'New meal'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Spacing.sm,
      children: [
        Text('Category', style: context.text.labelMedium),
        Wrap(
          spacing: Spacing.xs,
          children: [
            for (final option in MealCategory.values)
              FilterChip(
                selected: option == _category,
                onSelected: (_) => setState(() => _category = option),
                label: Text(categoryLabel(option)),
              ),
          ],
        ),
        TextField(
          controller: _name,
          maxLength: _maxNameLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Custom name (optional)', counterText: ''),
        ),
        Wrap(
          spacing: Spacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await pickDate(context, _date);
                if (picked != null) setState(() => _date = picked);
              },
              icon: const Icon(Icons.calendar_today_outlined, semanticLabel: 'Date'),
              label: Text(formatDate(context, _date)),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await pickTime(context, _time);
                if (picked != null) setState(() => _time = picked);
              },
              icon: const Icon(Icons.schedule_outlined, semanticLabel: 'Time'),
              label: Text(formatTime(context, _time)),
            ),
          ],
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

/// Asks for the name of a saved meal.
Future<String?> showNameDialog(BuildContext context, {required String initial}) =>
    showDialog<String>(context: context, builder: (_) => _NameDialog(initial));

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.initial);

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Save meal'),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: _maxNameLength,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (_) => _save(),
      decoration: const InputDecoration(labelText: 'Name', counterText: ''),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

/// Picks the day and meal a food is moved or copied to. Tapping a meal confirms. A category with no
/// meal on that day (snacks: always) can be created at the source meal's time.
Future<MealTarget?> showTransferDialog(
  BuildContext context, {
  required bool move,
  required String foodName,
  required Meal source,
}) => showDialog<MealTarget>(
  context: context,
  builder: (_) => _TransferDialog(move: move, foodName: foodName, source: source),
);

class _TransferDialog extends StatefulWidget {
  const _TransferDialog({required this.move, required this.foodName, required this.source});

  final bool move;
  final String foodName;
  final Meal source;

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  late LocalDate _date;
  late Future<List<Meal>> _meals;

  @override
  void initState() {
    super.initState();
    _load(widget.source.date);
  }

  void _load(LocalDate date) {
    _date = date;
    _meals = AppScope.of(context).log.meals(date, date);
  }

  Widget _choice(String label, MealTarget target) => InkWell(
    onTap: () => Navigator.pop(context, target),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
      child: Text(label, style: context.text.bodyLarge),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.move ? 'Move' : 'Copy'} ${widget.foodName} to'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.xs,
      children: [
        OutlinedButton(
          onPressed: () async {
            final picked = await pickDate(context, _date);
            if (picked != null) setState(() => _load(picked));
          },
          child: Text(formatDayLabel(context, _date)),
        ),
        FutureBuilder(
          key: ValueKey(_date),
          future: _meals,
          builder: (context, snapshot) {
            // Nothing until loaded, so a tap cannot duplicate a meal that is still loading.
            final meals = snapshot.data;
            if (meals == null) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final meal in meals)
                  if (!(widget.move && meal.id == widget.source.id))
                    _choice('${mealLabel(meal)} · ${formatTime(context, meal.time)}', ExistingMeal(meal.id)),
                for (final category in MealCategory.values)
                  if (category == MealCategory.snack || meals.every((m) => m.category != category))
                    _choice(
                      'New: ${categoryLabel(category)}',
                      NewMeal(MealDraft(category: category, customName: null, date: _date, time: widget.source.time)),
                    ),
              ],
            );
          },
        ),
      ],
    ),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
  );
}
