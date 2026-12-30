import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/meal.dart';
import '../domain/reminders.dart';

/// Local notifications: scheduled on the phone, no server involved.
class Notifications {
  Notifications();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
      // Permission is asked only when the user turns a reminder on.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  /// False if the user refuses notifications.
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  /// Schedules exactly [reminders], dropping the ones scheduled before.
  Future<void> replaceAll(List<Reminder> reminders) async {
    await _init();
    await _plugin.cancelAllPendingNotifications();
    for (final reminder in reminders) {
      final meal = switch (reminder.category) {
        MealCategory.breakfast => 'breakfast',
        MealCategory.lunch => 'lunch',
        MealCategory.dinner => 'dinner',
        _ => 'meal',
      };
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: 'Log your $meal?',
        body: 'Add what you ate while you still remember it.',
        // A single instant, so no time zone database is needed.
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('meal_reminders', 'Meal reminders'),
          iOS: DarwinNotificationDetails(),
        ),
        // Inexact needs no alarm permission; a few minutes late is fine here.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
