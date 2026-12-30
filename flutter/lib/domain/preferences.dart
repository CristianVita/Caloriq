import 'dates.dart';
import 'goals.dart';
import 'meal.dart';

/// User-selected appearance. [system] follows the device setting.
enum AppTheme {
  system('SYSTEM'),
  light('LIGHT'),
  dark('DARK');

  const AppTheme(this.dbName);

  /// The stored text (the Kotlin constant name).
  final String dbName;
}

class UserPreferences {
  const UserPreferences({
    this.theme = AppTheme.system,
    this.useDynamicColor = false,
    this.goals,
    this.reminders = const {},
    this.backupFolder,
    this.lastBackup,
    this.backupFailed = false,
    this.addBurned = false,
  });

  final AppTheme theme;
  final bool useDynamicColor;

  /// Null until the user sets daily targets.
  final DailyGoals? goals;

  /// The meals to be reminded of, and when; empty means no reminders.
  final Map<MealCategory, LocalTime> reminders;

  /// Where automatic backups go; null when they are off.
  final ({String uri, String name})? backupFolder;
  final DateTime? lastBackup;
  final bool backupFailed;

  /// Whether calories burned by activities add to what is left to eat.
  final bool addBurned;
}
