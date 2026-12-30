import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/reminders/clock_time.dart';

/// So many days ahead the phone knows when to remind. Every opening of the app begins them anew; whoever stays away for
/// longer is left in peace.
const reminderDays = 14;

/// When the phone reminds the reader: once a day at [at], but not on a day whose goal is reached. A reminder that comes
/// back by itself every day could not leave one out, so each day has its own.
List<DateTime> reminderTimes(ClockTime at, {required DateTime now, required bool isDoneToday}) {
  final local = now.toLocal();
  final today = LocalDay.of(now);
  // By the calendar, not in steps of 24 hours: the clocks may change in between.
  final days = [
    for (var ahead = 0; ahead < reminderDays; ahead++)
      DateTime(local.year, local.month, local.day + ahead, at.hour, at.minute),
  ];
  return [
    for (final moment in days)
      if (moment.isAfter(now) && !(isDoneToday && LocalDay.of(moment) == today)) moment,
  ];
}
