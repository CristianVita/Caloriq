import 'package:flutter/material.dart';

import '../domain/activity.dart';
import '../domain/dates.dart';
import 'activity_screen.dart';
import 'format.dart';
import 'theme.dart';

/// The activities done on [date] and what they burned.
class SportCard extends StatelessWidget {
  const SportCard({super.key, required this.date, required this.entries});

  final LocalDate date;
  final List<ActivityEntry> entries;

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  void _open(BuildContext context, ActivityEntry entry) => _push(
    context,
    ActivityScreen(date: date, activity: activities.where((a) => a.id == entry.activityId).firstOrNull, entry: entry),
  );

  @override
  Widget build(BuildContext context) {
    final burned = burnedTotal(entries);
    // A plan can be confirmed from its day on.
    final canConfirm = !date.isAfter(LocalDate.fromDateTime(DateTime.now()));
    final muted = context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);
    return Card(
      margin: EdgeInsets.zero,
      color: context.caloriqColors.card,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Sport', style: context.text.titleMedium),
                if (entries.any((e) => e.done)) Text('$burned kcal burned', style: muted),
              ],
            ),
            for (final entry in entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(activityIcon(entry.activityId), color: context.colors.primary),
                title: Text(activityTitle(entry)),
                subtitle: Text(entry.done ? '${entry.minutes} min' : 'Planned'),
                trailing: entry.done
                    ? Text('${kcalNumber(entry.kcal)} kcal', style: muted)
                    : canConfirm
                    ? FilledButton.tonal(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                        onPressed: () => _open(context, entry),
                        child: const Text('Confirm'),
                      )
                    : null,
                onTap: () => _open(context, entry),
              ),
            OutlinedButton.icon(
              onPressed: () => _push(context, ActivityPickerScreen(date: date)),
              icon: const Icon(Icons.add),
              label: const Text('Add activity'),
            ),
          ],
        ),
      ),
    );
  }
}
