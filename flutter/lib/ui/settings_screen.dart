import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/kotlin_import.dart';
import '../domain/preferences.dart';
import 'app_scope.dart';
import 'goals_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Kept equal to the version in pubspec.yaml (a test checks it).
const appVersion = '0.1.0';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) => const CaloriqScreen(
    title: 'Progress',
    children: [
      EmptyState(
        icon: Icons.monitor_weight_outlined,
        title: 'Track your journey',
        body: 'Weight trends and nutrition insights will be charted here.',
        badge: 'Coming soon',
      ),
    ],
  );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// Brings over the data of the earlier Android app from a copy of its database.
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
      say('Imported ${result.meals} meals, ${result.entries} foods eaten and ${result.foods} saved foods.');
    } on ImportException catch (e) {
      say(
        e.reason == ImportFailure.wrongVersion
            ? 'This database is from another version of Caloriq. Nothing was changed.'
            : 'This file is not a Caloriq database. Nothing was changed.',
      );
    }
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
          const SectionHeader('Data'),
          _card(context, [
            Text('Bring your diary from the earlier Caloriq app, using a copy of its database.', style: muted),
            OutlinedButton(onPressed: () => _import(context), child: const Text('Import database')),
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
                      Text('Your data stays on this device', style: context.text.titleMedium),
                      Text('Caloriq needs no account, subscription or cloud service.', style: muted),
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
