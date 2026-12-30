import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import 'app_scope.dart';
import 'goals_screen.dart';
import 'search_screen.dart';
import 'today_summary.dart';
import 'water_card.dart';
import 'widgets.dart';

/// The meal a "+" button adds to: the one usually eaten at this time.
int pendingMealNow(LocalDate date) =>
    PendingMeal(PendingMeal.categoryAt(LocalTime.fromDateTime(DateTime.now())), date).toMealId();

/// Daily overview: what was eaten today against the daily targets.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late final AppLifecycleListener _lifecycle;
  late LocalDate _date;
  late Stream<NutritionTotals?> _totals;

  @override
  void initState() {
    super.initState();
    _load();
    // The app may stay open past midnight.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_date != LocalDate.fromDateTime(DateTime.now())) setState(_load);
      },
    );
  }

  /// Null totals mean that nothing was eaten.
  void _load() {
    final log = AppScope.of(context).log;
    final date = _date = LocalDate.fromDateTime(DateTime.now());
    _totals = log
        .watchEntries(date, date)
        .map((entries) => entries.isEmpty ? null : NutritionTotals.of([for (final e in entries) e.nutrition]));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _push(Widget screen) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final preferences = AppScope.of(context).preferences;
    return StreamBuilder(
      stream: _totals,
      builder: (context, snapshot) => ValueListenableBuilder(
        valueListenable: preferences,
        builder: (context, prefs, _) => CaloriqScreen(
          title: 'Today',
          onAdd: () => _push(SearchScreen(mealId: pendingMealNow(LocalDate.fromDateTime(DateTime.now())))),
          children: [
            TodaySummary(totals: snapshot.data ?? NutritionTotals.of(const []), goals: prefs.goals),
            WaterCard(date: _date),
            prefs.goals == null
                ? FilledButton(onPressed: () => _push(const GoalsScreen()), child: const Text('Set daily goals'))
                : TextButton(onPressed: () => _push(const GoalsScreen()), child: const Text('Change daily goals')),
            if (snapshot.connectionState != ConnectionState.waiting && snapshot.data == null)
              const EmptyState(
                icon: Icons.restaurant_menu_outlined,
                title: 'Your day starts here',
                body: 'Meals, snacks and your daily calorie balance will appear on this screen.',
              ),
          ],
        ),
      ),
    );
  }
}
