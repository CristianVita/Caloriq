import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'data/activity_repository.dart';
import 'data/auto_backup.dart';
import 'data/database.dart';
import 'data/food_catalog_repository.dart';
import 'data/food_log_repository.dart';
import 'data/generic_food_catalog.dart';
import 'data/preferences_repository.dart';
import 'data/reminder_scheduler.dart';
import 'data/widget_updater.dart';
import 'network/food_database_api.dart';
import 'platform/backup_folder.dart';
import 'platform/notifications.dart';
import 'ui/app.dart';
import 'ui/app_scope.dart';

Future<void> main() async {
  // The splash screen stays until the database and settings are ready,
  // so the first frame is already in the chosen theme.
  WidgetsFlutterBinding.ensureInitialized();
  final database = await CaloriqDatabase.open(p.join(await getDatabasesPath(), CaloriqDatabase.fileName));
  final preferences = await PreferencesRepository.load();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final log = FoodLogRepository(database);
  final notifications = Notifications();
  ReminderScheduler(log, preferences, ActivityRepository(database), notifications).start();
  notifications.listen();
  const backupFolder = BackupFolder();
  if (backupFolder.supported) {
    AutoBackup(database, preferences, backupFolder).start();
    WidgetUpdater(database, log, preferences).start();
  }
  runApp(
    CaloriqApp(
      services: AppServices(
        database: database,
        log: log,
        notifications: notifications,
        catalog: FoodCatalogRepository(
          database,
          OpenFoodFactsApi(),
          GenericFoodCatalog(() => rootBundle.loadString(GenericFoodCatalog.asset)),
        ),
        preferences: preferences,
      ),
    ),
  );
}
