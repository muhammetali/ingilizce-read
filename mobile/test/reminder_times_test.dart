import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/reminders/clock_time.dart';
import 'package:litline/core/reminders/reminder_times.dart';

void main() {
  /// The first reminder after [now], which has to be followed by one a day at the same time.
  DateTime first(DateTime now, {ClockTime at = const ClockTime.stored('20:00'), bool isDoneToday = false}) {
    final times = reminderTimes(at, now: now, isDoneToday: isDoneToday);
    // Of the first days one can be over, and one done.
    expect(times.length, inInclusiveRange(reminderDays - 2, reminderDays));
    for (final (ahead, time) in times.indexed) {
      expect(time, DateTime(times[0].year, times[0].month, times[0].day + ahead, at.hour, at.minute));
    }
    return times.first;
  }

  test('the first is today while its time is still to come', () {
    expect(first(DateTime(2027, 3, 2, 19, 59)), DateTime(2027, 3, 2, 20));
  });

  test('the first is tomorrow once its time is over', () {
    expect(first(DateTime(2027, 3, 2, 20)), DateTime(2027, 3, 3, 20));
    expect(first(DateTime(2027, 12, 31, 23)), DateTime(2028, 1, 1, 20));
  });

  test('a day whose goal is reached has none', () {
    expect(first(DateTime(2027, 3, 2, 12), isDoneToday: true), DateTime(2027, 3, 3, 20));
  });

  test('a goal reached after midnight belongs to the day before, so the next evening has one', () {
    expect(first(DateTime(2027, 3, 3, 1), isDoneToday: true), DateTime(2027, 3, 3, 20));
  });

  test('a reminder after midnight belongs to the day before as well', () {
    const at = ClockTime.stored('00:30');
    expect(first(DateTime(2027, 3, 2, 22), at: at), DateTime(2027, 3, 3, 0, 30));
    expect(first(DateTime(2027, 3, 2, 22), at: at, isDoneToday: true), DateTime(2027, 3, 4, 0, 30));
  });

  test('the clock may change in between: the time on the wall stays', () {
    // Some night of these is one on which the clocks change, wherever clocks do change.
    for (var week = 0; week < 52; week += 2) {
      for (final time in reminderTimes(
        const ClockTime.stored('07:15'),
        now: DateTime(2027, 1, 1 + 7 * week),
        isDoneToday: false,
      )) {
        expect((time.hour, time.minute), (7, 15));
      }
    }
  });

  test('a time on the clock is written with two digits each', () {
    expect(ClockTime(hour: 7, minute: 5), '07:05');
    const evening = ClockTime.stored('20:45');
    expect((evening.hour, evening.minute), (20, 45));
  });
}
