import 'goals.dart';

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
  const UserPreferences({this.theme = AppTheme.system, this.useDynamicColor = false, this.goals});

  final AppTheme theme;
  final bool useDynamicColor;

  /// Null until the user sets daily targets.
  final DailyGoals? goals;
}
