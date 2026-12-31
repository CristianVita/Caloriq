import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/meal.dart';
import '../domain/reminders.dart';

/// What the user tapped on a "did you go?" notification.
typedef ActivityAnswer = ({int entryId, bool didNotGo});

/// Local notifications: scheduled on the phone, no server involved.
class Notifications {
  Notifications();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  /// The latest answer to "did you go?", until the app has dealt with it.
  final answer = ValueNotifier<ActivityAnswer?>(null);

  Future<void> _init() => _ready ??= _plugin.initialize(
    settings: InitializationSettings(
      android: const AndroidInitializationSettings('ic_notification'),
      // Permission is asked only when the user turns a reminder on.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: [
          DarwinNotificationCategory(
            'activity',
            actions: [
              for (final (id, label) in const [('yes', 'Yes'), ('no', 'No')])
                DarwinNotificationAction.plain(id, label, options: {DarwinNotificationActionOption.foreground}),
            ],
          ),
        ],
      ),
    ),
    onDidReceiveNotificationResponse: _onResponse,
  );

  /// Starts receiving answers, including the one that may have opened the app.
  Future<void> listen() async {
    await _init();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if (launch != null && launch.didNotificationLaunchApp && response != null) _onResponse(response);
  }

  void _onResponse(NotificationResponse response) {
    final payload = response.payload?.split(':');
    if (payload == null || payload.length != 2 || payload.first != 'activity') return;
    final id = int.tryParse(payload.last);
    if (id != null) answer.value = (entryId: id, didNotGo: response.actionId == 'no');
  }

  /// False if the user refuses notifications.
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  /// Schedules exactly [reminders], dropping the ones scheduled before.
  Future<void> replaceAll(List<Reminder> reminders, List<ActivityQuestion> questions) async {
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

    for (final question in questions) {
      await _plugin.zonedSchedule(
        id: 1000 + question.entryId,
        title: '${question.name} today: did you go?',
        body: 'Say yes to note how hard it was.',
        scheduledDate: tz.TZDateTime.from(question.at, tz.UTC),
        payload: 'activity:${question.entryId}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'activity_questions',
            'Sport questions',
            actions: [
              AndroidNotificationAction('yes', 'Yes', showsUserInterface: true),
              AndroidNotificationAction('no', 'No', showsUserInterface: true),
            ],
          ),
          iOS: DarwinNotificationDetails(categoryIdentifier: 'activity'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
