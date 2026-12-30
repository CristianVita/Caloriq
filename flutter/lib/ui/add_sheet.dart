import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/water.dart';
import '../domain/weight.dart';
import 'activity_screen.dart';
import 'app_scope.dart';
import 'progress_screen.dart';
import 'search_screen.dart';
import 'today_screen.dart';

enum _Add { food, activity, water, weight }

/// The "+" button: asks what to add to [date].
Future<void> showAddSheet(BuildContext context, LocalDate date) async {
  final services = AppScope.of(context);
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // Water and weight are measured, so they cannot be added ahead.
  final ahead = date.isAfter(LocalDate.fromDateTime(DateTime.now()));

  final choice = await showModalBottomSheet<_Add>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (context) {
      Widget option(_Add value, IconData icon, String label) =>
          ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(context, value));
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            option(_Add.food, Icons.restaurant, 'Food'),
            option(_Add.activity, Icons.fitness_center, 'Activity'),
            if (!ahead) ...[
              option(_Add.water, Icons.water_drop_outlined, 'Water  +$glassMl ml'),
              option(_Add.weight, Icons.monitor_weight_outlined, 'Weight'),
            ],
          ],
        ),
      );
    },
  );
  if (choice == null || !context.mounted) return;

  void push(Widget screen) => navigator.push(MaterialPageRoute<void>(builder: (_) => screen));

  switch (choice) {
    case _Add.food:
      push(SearchScreen(mealId: pendingMealNow(date)));
    case _Add.activity:
      push(ActivityPickerScreen(date: date));
    case _Add.water:
      await services.water.add(date, glassMl);
      messenger.showSnackBar(const SnackBar(content: Text('$glassMl ml of water added')));
    case _Add.weight:
      final entry = await showDialog<WeightEntry>(context: context, builder: (_) => WeightDialog(null, date: date));
      if (entry != null) await services.weights.save(entry);
  }
}
