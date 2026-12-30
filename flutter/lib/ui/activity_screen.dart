import 'package:flutter/material.dart';

import '../domain/activity.dart';
import '../domain/dates.dart';
import '../domain/weight.dart';
import 'app_scope.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

const _groupIcons = {
  'Walking and running': Icons.directions_run,
  'Cycling and cardio': Icons.directions_bike,
  'Gym': Icons.fitness_center,
  'Martial arts': Icons.sports_martial_arts,
  'Team sports': Icons.sports_soccer,
  'Racket sports': Icons.sports_tennis,
  'Dance and fitness': Icons.self_improvement,
  'Water': Icons.pool,
  'Winter': Icons.downhill_skiing,
  'Outdoor and games': Icons.park,
  'Home and daily life': Icons.home_outlined,
};

const _activityIcons = {
  'walking': Icons.directions_walk,
  'hiking': Icons.hiking,
  'backpacking': Icons.backpack_outlined,
  'stairs': Icons.stairs,
  'rowing': Icons.rowing,
  'boxing': Icons.sports_mma,
  'basketball': Icons.sports_basketball,
  'handball': Icons.sports_handball,
  'volleyball': Icons.sports_volleyball,
  'beach_volleyball': Icons.sports_volleyball,
  'rugby': Icons.sports_rugby,
  'surfing': Icons.surfing,
  'kayak': Icons.kayaking,
  'snowboard': Icons.snowboarding,
  'ice_skating': Icons.ice_skating,
  'skateboarding': Icons.skateboarding,
  'rollerblading': Icons.roller_skating,
  'golf': Icons.golf_course,
};

IconData activityIcon(String? id) {
  if (_activityIcons[id] case final icon?) return icon;
  for (final (group, list) in activityGroups) {
    if (list.any((a) => a.id == id)) return _groupIcons[group]!;
  }
  return Icons.directions_run;
}

/// "Aikido", "Running · 10" and the like.
String activityTitle(ActivityEntry entry) => entry.level.isEmpty ? entry.name : '${entry.name} · ${entry.level}';

/// The list of activities to log on [date], with search.
class ActivityPickerScreen extends StatefulWidget {
  const ActivityPickerScreen({super.key, required this.date});

  final LocalDate date;

  @override
  State<ActivityPickerScreen> createState() => _ActivityPickerScreenState();
}

class _ActivityPickerScreenState extends State<ActivityPickerScreen> {
  late final Future<List<ActivityEntry>> _recent = AppScope.of(context).activities.recent();
  var _query = '';

  Future<void> _open({Activity? activity, ActivityEntry? last, String? name}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => ActivityScreen(date: widget.date, activity: activity, last: last, name: name),
      ),
    );
    if (saved == true && mounted) Navigator.pop(context);
  }

  Widget _tile(Activity activity) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(activityIcon(activity.id), color: context.colors.primary),
    title: Text(activity.name),
    onTap: () => _open(activity: activity),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add activity')),
    body: SafeArea(
      top: false,
      child: FutureBuilder(
        future: _recent,
        builder: (context, snapshot) {
          final recent = snapshot.data ?? const <ActivityEntry>[];
          final query = _query.trim();
          final rows = <Widget>[
            TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Search activity'),
              onChanged: (text) => setState(() => _query = text),
            ),
            if (query.isEmpty) ...[
              if (recent.isNotEmpty) const SectionHeader('Recent'),
              for (final entry in recent)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(activityIcon(entry.activityId), color: context.colors.primary),
                  title: Text(activityTitle(entry)),
                  subtitle: Text('${entry.minutes} min · ${kcalNumber(entry.kcal)} kcal'),
                  onTap: () =>
                      _open(activity: activities.where((a) => a.id == entry.activityId).firstOrNull, last: entry),
                ),
              for (final (group, list) in activityGroups) ...[SectionHeader(group), for (final a in list) _tile(a)],
            ] else
              for (final a in activities.where((a) => a.matches(query))) _tile(a),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.edit_outlined, color: context.colors.primary),
              title: const Text('Something else'),
              subtitle: const Text('Type the name and the calories'),
              onTap: () => _open(name: query),
            ),
          ];
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.screen, vertical: Spacing.md),
            itemCount: rows.length,
            itemBuilder: (_, index) => rows[index],
          );
        },
      ),
    ),
  );
}

/// How long and how hard: a new entry, or the one in [entry].
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.date, this.activity, this.entry, this.last, this.name});

  final LocalDate date;

  /// Null for an activity the user names.
  final Activity? activity;

  /// The entry being edited.
  final ActivityEntry? entry;

  /// Where a new entry takes its level and duration from.
  final ActivityEntry? last;
  final String? name;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final ActivityEntry? _from = widget.entry ?? widget.last;
  late final _name = TextEditingController(text: _from?.name ?? widget.name ?? '');
  late final _minutes = TextEditingController(text: '${_from?.minutes ?? 30}');
  late final _weight = TextEditingController();
  late final _kcal = TextEditingController(text: _from == null || !_from.done ? '' : kcalNumber(_from.kcal));
  late int _level = _startLevel();

  /// The latest weight in the diary; null until read, or if there is none.
  double? _weightKg;
  var _weightRead = false;
  var _wrong = false;

  Activity? get _activity => widget.activity;

  /// A coming day only takes the sport; how it went is asked afterwards.
  bool get _planning => (widget.entry?.date ?? widget.date).isAfter(LocalDate.fromDateTime(DateTime.now()));

  /// A planned activity whose day has come.
  bool get _confirming => widget.entry?.done == false && !_planning;

  int _startLevel() {
    final activity = _activity;
    if (activity == null) return 0;
    final index = activity.levels.indexWhere((l) => l.label == _from?.level);
    return index < 0 ? activity.usual : index;
  }

  @override
  void initState() {
    super.initState();
    AppScope.of(context).weights.all().then((weights) {
      if (!mounted) return;
      setState(() {
        _weightKg = weights.lastOrNull?.kg;
        _weightRead = true;
        // An entry being edited keeps its stored calories until something changes.
        if (widget.entry == null || _confirming) _estimate();
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _minutes.dispose();
    _weight.dispose();
    _kcal.dispose();
    super.dispose();
  }

  /// Fills in the calories from the effort, the weight and the duration.
  void _estimate() {
    final activity = _activity;
    if (activity == null) return;
    final kg = _weightKg ?? positiveNumber(_weight.text);
    final minutes = int.tryParse(_minutes.text.trim());
    _kcal.text = kg == null || minutes == null || minutes <= 0
        ? ''
        : burnedKcal(activity.levels[_level].met, kg, minutes).round().toString();
  }

  Future<void> _save() async {
    final services = AppScope.of(context);
    final navigator = Navigator.of(context);
    final name = _activity?.name ?? _name.text.trim();
    final minutes = int.tryParse(_minutes.text.trim());
    final kcal = positiveNumber(_kcal.text);
    final planning = _planning;
    if (name.isEmpty ||
        (!planning && (minutes == null || minutes <= 0 || minutes > 24 * 60 || kcal == null || kcal > 20000))) {
      setState(() => _wrong = true);
      return;
    }
    final typedWeight = positiveNumber(_weight.text);
    if (!planning && _weightKg == null && typedWeight != null && typedWeight < 500) {
      await services.weights.save(WeightEntry(LocalDate.fromDateTime(DateTime.now()), typedWeight));
    }
    await services.activities.save(
      ActivityEntry(
        id: widget.entry?.id ?? 0,
        date: widget.entry?.date ?? widget.date,
        activityId: _activity?.id,
        name: name,
        level: planning ? '' : _activity?.levels[_level].label ?? '',
        minutes: minutes ?? 30,
        kcal: planning ? 0 : kcal!,
        done: !planning,
      ),
    );
    navigator.pop(true);
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    await AppScope.of(context).activities.delete(widget.entry!.id);
    navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final activity = _activity;
    const number = TextInputType.numberWithOptions(decimal: true);
    return SubScreen(
      title: activity?.name ?? 'Activity',
      actions: [
        if (widget.entry != null)
          IconButton(onPressed: _delete, tooltip: 'Delete', icon: const Icon(Icons.delete_outline)),
      ],
      children: [
        if (activity == null)
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
        if (_planning)
          Text(
            'You choose how it went after the session.',
            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        if (!_planning && activity != null && activity.levels.length > 1) ...[
          Text(activity.levelTitle, style: context.text.titleSmall),
          Wrap(
            spacing: Spacing.sm,
            children: [
              for (final (index, level) in activity.levels.indexed)
                ChoiceChip(
                  label: Text(level.label),
                  selected: index == _level,
                  onSelected: (_) => setState(() {
                    _level = index;
                    _estimate();
                  }),
                ),
            ],
          ),
        ],
        if (!_planning)
          TextField(
            controller: _minutes,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Duration (minutes)'),
            onChanged: (_) => setState(_estimate),
          ),
        if (!_planning && activity != null && _weightRead && _weightKg == null)
          TextField(
            controller: _weight,
            keyboardType: number,
            decoration: const InputDecoration(
              labelText: 'Your weight (kg)',
              helperText: 'Needed for the estimate. Saved to your weight diary.',
            ),
            onChanged: (_) => setState(_estimate),
          ),
        if (!_planning)
          TextField(
            controller: _kcal,
            keyboardType: number,
            decoration: InputDecoration(
              labelText: activity == null ? 'Calories burned (kcal)' : 'Calories burned (kcal, estimate)',
            ),
          ),
        if (_wrong)
          Text(
            'Fill in the name, the minutes and the calories.',
            style: context.text.bodySmall?.copyWith(color: context.colors.error),
          ),
        FilledButton(onPressed: _save, child: Text(_planning ? 'Plan' : 'Save')),
        if (_confirming) TextButton(onPressed: _delete, child: const Text("I didn't go")),
      ],
    );
  }
}
