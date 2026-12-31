import 'dates.dart';
import 'meal.dart';

/// The meals that can have a reminder.
const reminderMeals = [MealCategory.breakfast, MealCategory.lunch, MealCategory.dinner];

/// One notification to schedule; [id] is stable for a meal and day slot.
class Reminder {
  const Reminder(this.id, this.category, this.at);

  final int id;
  final MealCategory category;

  /// Local time.
  final DateTime at;
}

/// The reminders of the next [days] days, from [now]: one per day for each meal
/// in [times], except where that meal already has a food ([logged]). The phone
/// cannot check this when the time comes, so the list is rebuilt after every change.
List<Reminder> upcomingReminders(
  Map<MealCategory, LocalTime> times,
  Set<(LocalDate, MealCategory)> logged,
  DateTime now, {
  int days = 14,
}) {
  final today = LocalDate.fromDateTime(now);
  return [
    for (var day = 0; day < days; day++)
      for (final MapEntry(key: category, value: time) in times.entries)
        if (!logged.contains((today.plusDays(day), category)))
          if (DateTime(now.year, now.month, now.day + day, time.hour, time.minute) case final at when at.isAfter(now))
            Reminder(day * MealCategory.values.length + category.index, category, at),
  ];
}

/// Asks whether the planned activity [entryId] happened.
class ActivityQuestion {
  const ActivityQuestion(this.entryId, this.name, this.at);

  final int entryId;
  final String name;
  final DateTime at;
}
