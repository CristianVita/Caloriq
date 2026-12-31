import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/backup.dart';
import '../data/kotlin_import.dart';
import '../data/report.dart';
import '../data/xlsx.dart';
import '../domain/dates.dart';
import '../domain/meal.dart';
import '../domain/preferences.dart';
import '../domain/reminders.dart';
import 'app_scope.dart';
import 'format.dart';
import 'goals_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Kept equal to the version in pubspec.yaml (a test checks it).
const appVersion = '0.1.0';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// Meals and sport of a chosen period, as a spreadsheet to send to someone.
  Future<void> _report(BuildContext button) async {
    final services = AppScope.of(button);
    final messenger = ScaffoldMessenger.of(button);
    final box = button.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    // Zero days means everything.
    final days = await showDialog<int>(
      context: button,
      builder: (context) => SimpleDialog(
        title: const Text('Export to Excel'),
        children: [
          for (final (label, count) in const [('Last 7 days', 7), ('Last 30 days', 30), ('Everything', 0)])
            SimpleDialogOption(onPressed: () => Navigator.pop(context, count), child: Text(label)),
        ],
      ),
    );
    if (days == null) return;
    final today = LocalDate.fromDateTime(DateTime.now());
    final from = days == 0 ? LocalDate.ofEpochDay(0) : today.plusDays(1 - days);
    final sheets = buildReport(
      meals: await services.log.meals(from, today),
      entries: await services.log.entries(from, today),
      activities: await services.activities.done(from, today),
      goals: services.preferences.value.goals,
      today: today,
    );
    if (sheets == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Nothing logged in this period.')));
      return;
    }
    try {
      await services.backupFile.share(
        'caloriq-$today.xlsx',
        encodeXlsx(sheets),
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        origin: origin,
      );
    } on PlatformException {
      messenger.showSnackBar(const SnackBar(content: Text('The file could not be shared.')));
    }
  }

  /// Saves everything the user entered to a file of their choice.
  Future<void> _export(BuildContext button) async {
    final services = AppScope.of(button);
    final messenger = ScaffoldMessenger.of(button);
    final box = button.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    String? message;
    try {
      final bytes = await createBackup(services.database, services.preferences.export());
      final name = 'caloriq-backup-${DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now())}.db';
      if (await services.backupFile.save(name, bytes, origin: origin)) message = 'Backup saved.';
    } on PlatformException {
      message = 'The backup could not be saved.';
    }
    if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// Restores a backup, or brings over a copy of the earlier Android app's database.
  Future<void> _import(BuildContext context) async {
    final services = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) => messenger.showSnackBar(SnackBar(content: Text(message)));

    // No file type filter: phones rarely know what a ".db" file is.
    final file = await openFile();
    if (file == null) return;
    try {
      ImportResult result;
      try {
        result = await importKotlinDatabase(services.database, file.path);
      } on ImportException catch (e) {
        if (e.reason != ImportFailure.wouldOverwrite || !context.mounted) rethrow;
        final replace = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Replace the diary on this phone?'),
            content: const Text('All foods and meals already in this app will be deleted. This cannot be undone.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Replace', style: TextStyle(color: context.colors.error)),
              ),
            ],
          ),
        );
        if (replace != true) return;
        result = await importKotlinDatabase(services.database, file.path, replace: true);
      }
      await services.preferences.importKotlin(result.settings);
      final weights = result.weights > 0 ? ', ${result.weights} weights' : '';
      say('Imported ${result.meals} meals, ${result.entries} foods eaten, ${result.foods} saved foods$weights.');
    } on ImportException catch (e) {
      say(
        e.reason == ImportFailure.wrongVersion
            ? 'This database is from another version of Caloriq. Nothing was changed.'
            : 'This file is not a Caloriq database. Nothing was changed.',
      );
    }
  }

  static const _defaultTimes = {
    MealCategory.breakfast: LocalTime(9, 0),
    MealCategory.lunch: LocalTime(13, 30),
    MealCategory.dinner: LocalTime(20, 0),
  };

  Future<void> _toggleReminder(BuildContext context, MealCategory category, bool on) async {
    final services = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (on && !(await services.notifications?.requestPermission() ?? true)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Notifications are blocked. Allow them in the phone settings for Caloriq.')),
      );
      return;
    }
    await services.preferences.setReminder(category, on ? _defaultTimes[category] : null);
  }

  Widget _reminderRow(BuildContext context, MealCategory category, LocalTime? time) => Row(
    children: [
      Expanded(child: Text(categoryLabel(category), style: context.text.titleMedium)),
      if (time != null)
        TextButton(
          onPressed: () async {
            final preferences = AppScope.of(context).preferences;
            final picked = await pickTime(context, time);
            if (picked != null) await preferences.setReminder(category, picked);
          },
          child: Text(formatTime(context, time)),
        ),
      Switch(value: time != null, onChanged: (on) => _toggleReminder(context, category, on)),
    ],
  );

  Future<void> _chooseFolder(BuildContext context) async {
    final services = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final folder = await services.backupFolder.pick();
      if (folder != null) await services.preferences.setBackupFolder(folder);
    } on PlatformException {
      messenger.showSnackBar(const SnackBar(content: Text('This folder cannot be used.')));
    }
  }

  Widget _backupCard(BuildContext context, UserPreferences prefs, TextStyle? muted) {
    final folder = prefs.backupFolder;
    final last = prefs.lastBackup;
    return _card(context, [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Automatic backup', style: context.text.titleMedium),
        subtitle: Text('One file a day, the last 7 are kept. Not encrypted.', style: muted),
        value: folder != null,
        onChanged: (on) => on ? _chooseFolder(context) : AppScope.of(context).preferences.setBackupFolder(null),
      ),
      if (folder != null) ...[
        Text('Folder: ${folder.name}', style: muted),
        if (prefs.backupFailed)
          Text(
            'The last backup failed. Choose the folder again.',
            style: context.text.bodySmall?.copyWith(color: context.colors.error),
          )
        else if (last != null)
          Text(
            'Last backup: ${formatDayLabel(context, LocalDate.fromDateTime(last))}, '
            '${formatTime(context, LocalTime.fromDateTime(last))}',
            style: muted,
          ),
        TextButton(onPressed: () => _chooseFolder(context), child: const Text('Change folder')),
      ],
    ]);
  }

  Widget _card(BuildContext context, List<Widget> children) => Card(
    color: context.colors.surfaceContainerLow,
    child: Padding(
      padding: const EdgeInsets.all(Spacing.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Spacing.md, children: children),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final preferences = AppScope.of(context).preferences;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return ValueListenableBuilder(
      valueListenable: preferences,
      builder: (context, prefs, _) => CaloriqScreen(
        title: 'Settings',
        children: [
          OutlinedButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const GoalsScreen())),
            child: const Text('Daily goals'),
          ),
          const SectionHeader('Sport'),
          _card(context, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Add burned calories', style: context.text.titleMedium),
              subtitle: Text(
                'What you burn is added to what you can still eat. The figures are estimates, often generous.',
                style: muted,
              ),
              value: prefs.addBurned,
              onChanged: preferences.setAddBurned,
            ),
          ]),
          const SectionHeader('Appearance'),
          _card(context, [
            Text('Theme', style: context.text.titleMedium),
            SegmentedButton<AppTheme>(
              segments: const [
                ButtonSegment(value: AppTheme.system, label: Text('System')),
                ButtonSegment(value: AppTheme.light, label: Text('Light')),
                ButtonSegment(value: AppTheme.dark, label: Text('Dark')),
              ],
              selected: {prefs.theme},
              onSelectionChanged: (selection) => preferences.setTheme(selection.single),
            ),
            // Wallpaper colours exist only on Android.
            if (defaultTargetPlatform == TargetPlatform.android)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Dynamic colour', style: context.text.titleMedium),
                subtitle: Text('Use wallpaper colours instead of emerald', style: muted),
                value: prefs.useDynamicColor,
                onChanged: preferences.setUseDynamicColor,
              ),
          ]),
          const SectionHeader('Reminders'),
          _card(context, [
            Text('A notification if a meal is not logged yet at this time.', style: muted),
            for (final category in reminderMeals) _reminderRow(context, category, prefs.reminders[category]),
          ]),
          if (AppScope.of(context).backupFolder.supported) ...[
            const SectionHeader('Backup'),
            _backupCard(context, prefs, muted),
          ],
          const SectionHeader('Data'),
          _card(context, [
            Text(
              'A backup holds your foods, meals, recipes, activities, weights, water and goals. Keep a copy somewhere else, in '
              'case you lose the phone or delete the app. It is not encrypted.',
              style: muted,
            ),
            Builder(
              builder: (button) => FilledButton(onPressed: () => _export(button), child: const Text('Export backup')),
            ),
            OutlinedButton(onPressed: () => _import(context), child: const Text('Restore backup')),
          ]),
          _card(context, [
            Text('A table of your meals and sport, in Romanian, for example for a nutritionist.', style: muted),
            Builder(
              builder: (button) =>
                  OutlinedButton(onPressed: () => _report(button), child: const Text('Export to Excel')),
            ),
          ]),
          const SectionHeader('About'),
          _card(context, [
            Row(
              spacing: Spacing.md,
              children: [
                Icon(Icons.lock_outline, color: context.colors.primary),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No account, no subscription', style: context.text.titleMedium),
                      Text(
                        'Your diary is kept on your phone. Food searches and barcodes go to Open Food Facts. '
                        "Your phone's own backup (Google or iCloud) may keep a copy.",
                        style: muted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Text('Version $appVersion', style: muted),
          ]),
        ],
      ),
    );
  }
}
