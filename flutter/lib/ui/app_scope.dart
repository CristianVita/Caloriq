import 'package:flutter/widgets.dart';

import '../data/database.dart';
import '../data/food_catalog_repository.dart';
import '../data/food_log_repository.dart';
import '../data/preferences_repository.dart';

/// What every screen works with.
class AppServices {
  const AppServices({required this.database, required this.log, required this.catalog, required this.preferences});

  final CaloriqDatabase database;
  final FoodLogRepository log;
  final FoodCatalogRepository catalog;
  final PreferencesRepository preferences;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope old) => services != old.services;
}
