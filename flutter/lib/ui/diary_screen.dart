import 'package:flutter/material.dart';

import '../domain/preferences.dart';
import '../domain/goals.dart';
import '../domain/activity.dart';
import '../domain/dates.dart';
import '../domain/food.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import 'add_sheet.dart';
import 'app_scope.dart';
import 'day_summary.dart';
import 'entry_screen.dart';
import 'format.dart';
import 'meal_dialogs.dart';
import 'search_screen.dart';
import 'sport_card.dart';
import 'theme.dart';
import 'water_card.dart';
import 'widgets.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  var _date = LocalDate.fromDateTime(DateTime.now());
  late Stream<(List<Meal>, List<FoodEntry>, List<ActivityEntry>)> _day;
  final _collapsed = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final services = AppScope.of(context);
    final date = _date;
    _day = services.database.watch(
      () async => (
        await services.log.meals(date, date),
        await services.log.entries(date, date),
        await services.activities.on(date),
      ),
    );
  }

  /// The daily targets, with the burned calories added when the user wants that.
  DailyGoals? _goals(UserPreferences prefs, int burned) {
    final goals = prefs.goals;
    if (goals == null || !prefs.addBurned) return goals;
    return DailyGoals(goals.energyKcal + burned, goals.protein, goals.carbs, goals.fat);
  }

  void _show(LocalDate date) => setState(() {
    _date = date;
    _load();
  });

  Future<void> _newMeal() async {
    final log = AppScope.of(context).log;
    final draft = await showMealDialog(
      context,
      isEditing: false,
      initial: MealDraft(
        category: MealCategory.breakfast,
        customName: null,
        date: _date,
        time: LocalTime.fromDateTime(DateTime.now()),
      ),
    );
    if (draft != null) await log.createMeal(draft);
  }

  @override
  Widget build(BuildContext context) {
    final preferences = AppScope.of(context).preferences;
    return StreamBuilder(
      // A new stream per day, so the previous day is never shown under a new date.
      key: ValueKey(_date),
      stream: _day,
      builder: (context, snapshot) => ValueListenableBuilder(
        valueListenable: preferences,
        builder: (context, prefs, _) {
          final data = snapshot.data;
          final sections = data == null ? const <MealSection>[] : mealSections(data.$1, data.$2);
          return CaloriqScreen(
            title: 'Diary',
            onAdd: () => showAddSheet(context, _date),
            children: [
              _dateSelector(context),
              if (data != null && sections.isEmpty)
                const EmptyState(
                  icon: Icons.event_note_outlined,
                  title: 'No meals on this day',
                  body: 'Tap + to add the foods you ate, weighed on your kitchen scale.',
                ),
              if (sections.isNotEmpty) ...[
                DaySummary(
                  totals: NutritionTotals.of([for (final e in data!.$2) e.nutrition]),
                  goals: _goals(prefs, burnedTotal(data.$3)),
                ),
                for (final section in sections)
                  _MealCard(
                    key: ValueKey(section.meal.id),
                    section: section,
                    expanded: !_collapsed.contains(section.meal.id),
                    onToggle: () => setState(() {
                      if (!_collapsed.remove(section.meal.id)) _collapsed.add(section.meal.id);
                    }),
                  ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: _newMeal, child: const Text('Add meal')),
              ),
              if (data != null) SportCard(date: _date, entries: data.$3),
              // Water is only counted once drunk.
              if (!_date.isAfter(LocalDate.fromDateTime(DateTime.now()))) WaterCard(date: _date),
            ],
          );
        },
      ),
    );
  }

  Widget _dateSelector(BuildContext context) => Row(
    children: [
      IconButton(
        onPressed: () => _show(_date.plusDays(-1)),
        tooltip: 'Previous day',
        icon: const Icon(Icons.keyboard_arrow_left),
      ),
      Expanded(
        child: TextButton(
          onPressed: () async {
            final picked = await pickDate(context, _date);
            if (picked != null) _show(picked);
          },
          child: Text(
            formatDayLabel(context, _date),
            style: context.text.titleMedium?.copyWith(color: context.colors.primary),
          ),
        ),
      ),
      IconButton(
        onPressed: () => _show(_date.plusDays(1)),
        tooltip: 'Next day',
        icon: const Icon(Icons.keyboard_arrow_right),
      ),
    ],
  );
}

class _MealCard extends StatefulWidget {
  const _MealCard({super.key, required this.section, required this.expanded, required this.onToggle});

  final MealSection section;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  State<_MealCard> createState() => _MealCardState();
}

class _MealCardState extends State<_MealCard> {
  Meal get _meal => widget.section.meal;

  void _push(Widget screen) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _edit() async {
    final log = AppScope.of(context).log;
    final draft = await showMealDialog(
      context,
      isEditing: true,
      initial: MealDraft(category: _meal.category, customName: _meal.customName, date: _meal.date, time: _meal.time),
    );
    if (draft != null) await log.updateMeal(_meal.id, draft);
  }

  Future<void> _saveForLater() async {
    final log = AppScope.of(context).log;
    final messenger = ScaffoldMessenger.of(context);
    final id = _meal.id;
    final name = await showNameDialog(context, initial: mealLabel(_meal));
    if (name == null) return;
    await log.saveMeal(id, name);
    messenger.showSnackBar(const SnackBar(content: Text('Meal saved. You find it under "Add food".')));
  }

  Future<void> _delete() async {
    final log = AppScope.of(context).log;
    final id = _meal.id;
    if (await confirmDelete(
      context,
      'Delete this meal?',
      'The meal and all its foods will be deleted. This cannot be undone.',
    )) {
      await log.deleteMeal(id);
    }
  }

  Future<void> _transfer(FoodEntry entry, {required bool move}) async {
    final log = AppScope.of(context).log;
    final messenger = ScaffoldMessenger.of(context);
    final target = await showTransferDialog(context, move: move, foodName: entry.foodName, source: _meal);
    if (target == null) return;
    await (move ? log.moveEntry(entry.id, target) : log.copyEntry(entry.id, target));
    // The result may be on another day, out of sight.
    messenger.showSnackBar(SnackBar(content: Text(move ? 'Food moved' : 'Food copied')));
  }

  @override
  Widget build(BuildContext context) {
    final accent = CaloriqColors.meal(_meal.category);
    final colors = context.caloriqColors;
    final section = widget.section;
    final totals = section.totals;
    final shares = macroShares(totals);
    const white = Colors.white;

    return Card(
      color: colors.card,
      elevation: 6,
      shadowColor: accent,
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: accent,
              child: InkWell(
                onTap: widget.onToggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.xs, 0, Spacing.xs),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              mealLabel(_meal),
                              style: context.text.titleMedium?.copyWith(color: white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              formatTime(context, _meal.time),
                              style: context.text.bodySmall?.copyWith(color: white),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatTotal(totals.energyKcal, formatKcal),
                        style: context.text.titleLarge?.copyWith(color: white),
                      ),
                      PopupMenuButton<VoidCallback>(
                        iconColor: white,
                        tooltip: 'Meal options',
                        onSelected: (action) => action(),
                        itemBuilder: (context) => [
                          PopupMenuItem(value: _edit, child: const Text('Edit meal')),
                          if (section.entries.isNotEmpty)
                            PopupMenuItem(value: _saveForLater, child: const Text('Save as a saved meal')),
                          PopupMenuItem(
                            value: _delete,
                            child: Text('Delete meal', style: TextStyle(color: context.colors.error)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (section.entries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Spacing.xs,
                  children: [
                    if (shares != null)
                      Animated(
                        value: 1,
                        builder: (context, grown) => SegmentBar(
                          parts: [
                            (shares.protein / 100 * grown, colors.protein),
                            (shares.carbs / 100 * grown, colors.carbs),
                            (shares.fat / 100 * grown, colors.fat),
                          ],
                          track: context.colors.outlineVariant,
                          height: 8,
                        ),
                      ),
                    Row(
                      spacing: Spacing.md,
                      children: [
                        _macro('Protein', totals.protein, colors.protein),
                        _macro('Carbs', totals.carbs, colors.carbs),
                        _macro('Fat', totals.fat, colors.fat),
                      ],
                    ),
                  ],
                ),
              ),
            if (widget.expanded) ...[
              if (section.entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.xs),
                  child: Text(
                    'No foods yet',
                    style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
              for (final entry in section.entries) ...[
                Divider(height: 1, indent: Spacing.md, endIndent: Spacing.md, color: context.colors.outlineVariant),
                _entryRow(context, entry),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                  child: TextButton.icon(
                    onPressed: () => _push(SearchScreen(mealId: _meal.id)),
                    icon: const Icon(Icons.add),
                    label: const Text('Add food'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _macro(String label, NutrientTotal total, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: context.text.labelMedium?.copyWith(color: color)),
      Text(formatTotal(total, (v) => formatGrams(context, v)), style: context.text.titleSmall),
    ],
  );

  Widget _entryRow(BuildContext context, FoodEntry entry) => InkWell(
    onTap: () => _push(EntryScreen(entryId: entry.id)),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.xs, 0, Spacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.foodName, style: context.text.bodyLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  formatAmount(context, entry.quantity, entry.quantityUnit),
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Text(formatKcal(entry.nutrition.energyKcal), style: context.text.bodyMedium),
          PopupMenuButton<bool>(
            tooltip: 'Edit ${entry.foodName}',
            onSelected: (move) => _transfer(entry, move: move),
            itemBuilder: (context) => const [
              PopupMenuItem(enabled: false, height: 32, child: Text('Edit meal menu')),
              PopupMenuItem(value: true, child: Text('Move to another meal')),
              PopupMenuItem(value: false, child: Text('Copy to another meal')),
            ],
          ),
        ],
      ),
    ),
  );
}
