import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../data/activity_repository.dart';
import '../data/database.dart';
import '../data/food_catalog_repository.dart';
import '../data/food_log_repository.dart';
import '../data/preferences_repository.dart';
import '../data/recipe_repository.dart';
import '../data/water_repository.dart';
import '../data/weight_repository.dart';
import '../platform/backup_file.dart';
import '../platform/backup_folder.dart';
import '../platform/claude_app.dart';
import '../platform/meal_photo.dart';
import '../platform/notifications.dart';

/// What every screen works with.
class AppServices {
  const AppServices({
    required this.database,
    required this.log,
    required this.catalog,
    required this.preferences,
    this.claude = const ClaudeApp(),
    this.pickPhoto = pickMealPhoto,
    this.backupFile = const BackupFile(),
    this.backupFolder = const BackupFolder(),
    this.notifications,
  });

  final CaloriqDatabase database;
  WeightRepository get weights => WeightRepository(database);
  WaterRepository get water => WaterRepository(database);
  RecipeRepository get recipes => RecipeRepository(database);
  ActivityRepository get activities => ActivityRepository(database);
  final FoodLogRepository log;
  final FoodCatalogRepository catalog;
  final PreferencesRepository preferences;
  final ClaudeApp claude;
  final BackupFile backupFile;
  final BackupFolder backupFolder;

  /// Null where notifications are not available (tests).
  final Notifications? notifications;
  final Future<Uint8List?> Function({required bool fromCamera}) pickPhoto;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope old) => services != old.services;
}
